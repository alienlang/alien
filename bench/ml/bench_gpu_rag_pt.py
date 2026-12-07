#!/usr/bin/env python3
"""PyTorch 2.17 + FAISS GPU reference & benchmark for Wave 5 Full-Stack GPU RAG Engine.

Modes:
  --mode prepare : Tokenize the 64-passage knowledge corpus & 5 semantic queries (CPU-only).
  --mode bench   : Run exact BF16 (TF32 off) parity references and live GPU benchmarks for:
                   (1) Qwen3-Embedding-8B BF16 eager & torch.compile (docs/sec & tok/s)
                   (2) 100K & 1M x 4096-d vector search (PyTorch GPU exact + FAISS GPU Flat & IVF-SQ8)
                   (3) Qwen3-Reranker-8B BF16 (pairs/sec & Top-32 latency)
                   (4) Full End-to-End Semantic RAG (Query -> Embed -> 1M Search -> Rerank Top-3)
  --mode verify  : Compare Alien-ML exported embeddings/scores/rankings against PyTorch references.
"""

import argparse
import json
import math
import mmap
import os
import re
import struct
import time
from pathlib import Path

import numpy as np


# ---------------------------------------------------------------------------
# Minimal Exact Qwen3 Byte-Level BPE Tokenizer (zero external HF dependency)
# ---------------------------------------------------------------------------

def _bytes_to_unicode():
    bs = (
        list(range(ord("!"), ord("~") + 1))
        + list(range(ord("¡"), ord("¬") + 1))
        + list(range(ord("®"), ord("ÿ") + 1))
    )
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class Qwen3BPETokenizer:
    """Exact byte-level BPE tokenizer reading HuggingFace vocab.json + merges.txt + tokenizer_config.json."""

    # Standard GPT-2 / Qwen2.5 / Qwen3 ASCII-compatible regex split pattern.
    PAT = re.compile(
        r"""(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\nA-Za-z0-9]?[A-Za-z]+|[0-9]| ?[^\sA-Za-z0-9]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"""
    )

    def __init__(self, ckpt_dir: str):
        p = Path(ckpt_dir)
        with open(p / "vocab.json", "r", encoding="utf-8") as f:
            self.encoder = json.load(f)
        self.decoder = {v: k for k, v in self.encoder.items()}
        self.byte_encoder = _bytes_to_unicode()
        merges = []
        with open(p / "merges.txt", "r", encoding="utf-8") as f:
            for line in f:
                line = line.rstrip("\n")
                if not line or line.startswith("#version"):
                    continue
                parts = line.split(" ")
                if len(parts) == 2:
                    merges.append((parts[0], parts[1]))
        self.bpe_ranks = dict(zip(merges, range(len(merges))))
        self.cache = {}
        self.special = {}
        cfg_path = p / "tokenizer_config.json"
        if cfg_path.is_file():
            with open(cfg_path, "r", encoding="utf-8") as f:
                tc = json.load(f)
            for k, v in tc.get("added_tokens_decoder", {}).items():
                self.special[v["content"]] = int(k)
        # Longest special tokens first for deterministic splitting.
        self._special_re = (
            re.compile("(" + "|".join(re.escape(k) for k in sorted(self.special, key=len, reverse=True)) + ")")
            if self.special
            else None
        )

    def _bpe(self, token: str):
        if token in self.cache:
            return self.cache[token]
        word = tuple(token)
        if len(word) <= 1:
            self.cache[token] = word
            return word
        while True:
            pairs = set(zip(word[:-1], word[1:]))
            bigram = min(pairs, key=lambda pair: self.bpe_ranks.get(pair, float("inf")))
            if bigram not in self.bpe_ranks:
                break
            first, second = bigram
            new_word = []
            i = 0
            while i < len(word):
                try:
                    j = word.index(first, i)
                except ValueError:
                    new_word.extend(word[i:])
                    break
                new_word.extend(word[i:j])
                i = j
                if word[i] == first and i < len(word) - 1 and word[i + 1] == second:
                    new_word.append(first + second)
                    i += 2
                else:
                    new_word.append(word[i])
                    i += 1
            word = tuple(new_word)
            if len(word) == 1:
                break
        self.cache[token] = word
        return word

    def encode(self, text: str, append_eos: bool = False):
        ids = []
        chunks = self._special_re.split(text) if self._special_re else [text]
        for chunk in chunks:
            if not chunk:
                continue
            if chunk in self.special:
                ids.append(self.special[chunk])
                continue
            for m in self.PAT.findall(chunk):
                tok = "".join(self.byte_encoder[b] for b in m.encode("utf-8"))
                for sub in self._bpe(tok):
                    ids.append(self.encoder[sub])
        if append_eos:
            ids.append(self.special.get("<|endoftext|>", 151643))
        return ids

    def token_id(self, tok: str) -> int:
        if tok in self.special:
            return self.special[tok]
        return self.encoder[tok]


# ---------------------------------------------------------------------------
# Diverse 64-Passage Knowledge Corpus + 5 Semantic Queries
# ---------------------------------------------------------------------------

CORPUS_64 = [
    # 0: FlashAttention-2 & GPU SRAM tiling (Target for Query 0)
    "FlashAttention-2 computes exact scaled dot-product attention without materializing the quadratic N-by-N score matrix in GPU HBM. By tiling queries, keys, and values inside fast on-chip SRAM and maintaining running row-wise log-sum-exp statistics via online softmax, it reduces HBM traffic from O(N^2) to O(N) while achieving over 70% of peak Tensor Core FLOPS on A100 and H100 GPUs.",
    # 1: Hard distractor for Query 0 (standard attention / transformer history)
    "The original Transformer architecture introduced multi-head self-attention in 2017 to replace recurrent neural networks in machine translation. Standard eager attention implementations materialize the full sequence-length-squared attention matrix in global memory before applying dropout and softmax.",
    # 2: CRISPR-Cas9 gene editing (Target for Query 1)
    "CRISPR-Cas9 is a programmable genome editing system derived from bacterial adaptive immunity. A synthetic single-guide RNA directs the Cas9 endonuclease to a complementary 20-nucleotide DNA target adjacent to a protospacer adjacent motif (PAM), where Cas9 introduces a double-strand break repaired by non-homologous end joining or homology-directed repair.",
    # 3: Hard distractor for Query 1 (mRNA vaccines)
    "Messenger RNA vaccines deliver lipid-nanoparticle encapsulated transcripts encoding viral surface antigens directly into host cell cytoplasm. Ribosomes translate these transient transcripts into proteins that elicit neutralizing antibodies and T-cell immunity without altering nuclear DNA.",
    # 4: Raft distributed consensus (Target for Query 2)
    "The Raft consensus algorithm guarantees replicated state machine safety across crash-faulty nodes by decomposing consensus into leader election, log replication, and safety invariants. A candidate wins election only with votes from a strict majority quorum, and committed entries from previous terms are preserved by the Log Matching and Leader Completeness properties.",
    # 5: Hard distractor for Query 2 (Byzantine fault tolerance)
    "Practical Byzantine Fault Tolerance (PBFT) tolerates up to f arbitrary or malicious node failures in a network of 3f + 1 replicas using three phases of all-to-all message exchange: pre-prepare, prepare, and commit, at the cost of quadratic communication overhead.",
    # 6: James Webb Space Telescope L2 orbit (Target for Query 3)
    "The James Webb Space Telescope operates in a halo orbit around the Sun-Earth L2 Lagrange point approximately 1.5 million kilometers from Earth. Its five-layer Kapton sunshield blocks solar, terrestrial, and lunar infrared radiation so its 6.5-meter gold-coated beryllium primary mirror and Mid-Infrared Instrument stay below 40 Kelvin.",
    # 7: Hard distractor for Query 3 (Hubble Space Telescope)
    "The Hubble Space Telescope orbits Earth in low Earth orbit at roughly 540 kilometers altitude, observing primarily in ultraviolet, visible, and near-infrared wavelengths. Five Space Shuttle servicing missions upgraded its cameras and gyroscopes between 1993 and 2009.",
    # 8: Inverted File Scalar Quantization (IVF-SQ8) (Target for Query 4)
    "IVF-SQ8 accelerates billion-scale approximate nearest neighbor vector search by partitioning vectors into k-means Voronoi cells (inverted lists) and compressing each high-dimensional float coordinate into an 8-bit integer with per-vector scaling. At query time only the nearest nprobe lists are scanned using hardware INT8 dot-product instructions, cutting VRAM usage by 4x while preserving over 98% recall.",
    # 9: Hard distractor for Query 4 (HNSW graph index)
    "Hierarchical Navigable Small World (HNSW) builds a multi-layer proximity graph where upper layers provide long-range greedy routing and the bottom layer connects fine-grained local neighborhoods. While HNSW offers low CPU query latency, its pointer-chasing graph traversal has irregular memory access patterns and high RAM overhead.",
    # 10..63: 54 diverse knowledge passages across domains
    "Photosynthesis in C4 plants such as maize and sugarcane spatially separates initial carbon fixation in mesophyll cells from the Calvin cycle in bundle-sheath cells, minimizing photorespiration under hot and arid climates.",
    "The Rosetta Stone, carved in 196 BCE during the Ptolemaic dynasty, carries a royal decree in Egyptian hieroglyphs, Demotic script, and Ancient Greek, enabling Jean-Francois Champollion to decipher hieroglyphs in 1822.",
    "B-trees and B+ trees optimize disk-backed database indexing by keeping branching factors high so tree height stays logarithmic and leaf pages remain linked sequentially for efficient range scans.",
    "Superconducting qubits such as transmons use Josephson junctions cooled inside dilution refrigerators to roughly 15 millikelvin to form anharmonic microwave oscillators controlled by shaped nanosecond pulses.",
    "The Treaty of Westphalia in 1648 ended the Thirty Years War in central Europe and established the legal principle of territorial state sovereignty in international diplomacy.",
    "Aerobic cellular respiration oxidizes glucose through glycolysis, pyruvate decarboxylation, the citric acid cycle, and oxidative phosphorylation across the inner mitochondrial membrane to synthesize roughly 30 to 32 ATP molecules.",
    "Rotary Position Embedding (RoPE) encodes relative token distances directly into self-attention queries and keys by rotating consecutive feature pairs in the complex plane by position-dependent angles.",
    "Plate tectonics explains continental drift, mid-ocean ridge seafloor spreading, deep-ocean subduction trenches, and seismic belts through the slow convective motion of Earth's lithospheric plates over the asthenosphere.",
    "TCP congestion control algorithms such as CUBIC and BBR regulate packet sending rates to avoid network bufferbloat while maximizing link utilization across high bandwidth-delay product paths.",
    "Impressionist painters in late nineteenth-century Paris broke with academic studio traditions by painting en plein air with rapid visible brushstrokes that captured transient sunlight and atmospheric color.",
    "Grouped-Query Attention (GQA) shares each key and value projection head across multiple query heads, reducing autoregressive KV cache memory footprint and decode memory bandwidth proportionally to the group ratio.",
    "The Byzantine Empire's Hagia Sophia in Istanbul, completed in 537 CE under Emperor Justinian I, pioneered the massive pendentive dome structure spanning over 31 meters in diameter.",
    "Sourdough fermentation relies on a symbiotic culture of wild yeasts and lactic acid bacteria that acidify wheat dough, improving shelf life, mineral bioavailability, and complex aromatic flavor profiles.",
    "In linear algebra, the Singular Value Decomposition factors any real m-by-n matrix into orthogonal singular vectors and non-negative singular values, underpinning low-rank approximation and principal component analysis.",
    "Deep-sea hydrothermal vents along mid-ocean ridges sustain chemosynthetic ecosystems where sulfur-oxidizing bacteria convert hydrogen sulfide and carbon dioxide into organic biomass without sunlight.",
    "Modern out-of-order superscalar CPUs exploit instruction-level parallelism via register renaming, speculative branch prediction, reorder buffers, and wide SIMD vector execution units.",
    "The Silk Road was an interconnected network of overland caravan routes and maritime passages linking Chang'an in China with Central Asia, Persia, India, and the Mediterranean world for over fifteen centuries.",
    "Lithium iron phosphate (LFP) cathode chemistry trades slightly lower gravimetric energy density for superior thermal stability, cobalt-free raw materials, and thousands of deep charge-discharge cycles.",
    "In macroeconomics, central banks adjust short-term policy interest rates and conduct open-market bond operations to anchor inflation expectations while supporting maximum sustainable employment.",
    "Coral reefs construct calcium carbonate skeletons through mutualism between stony coral polyps and photosynthetic zooxanthellae algae, which expel under prolonged marine heatwaves causing coral bleaching.",
    "Compiler static single assignment (SSA) form ensures every virtual register is defined exactly once, simplifying dead-code elimination, global value numbering, and register liveness analysis.",
    "Classical Baroque counterpoint reached its zenith in Johann Sebastian Bach's fugues, where an initial melodic subject is systematically answered and interwoven across independent polyphonic voices.",
    "Machu Picchu, constructed in the fifteenth century by Inca Emperor Pachacuti high in the Peruvian Andes, demonstrates dry-stone ashlar masonry fitted precisely without mortar to withstand earthquakes.",
    "Bayesian inference updates a prior probability distribution over model parameters with observed data likelihood via Bayes' theorem to yield a posterior distribution quantifying epistemic uncertainty.",
    "High-bandwidth memory (HBM2e and HBM3) stacks DRAM dies vertically using through-silicon vias on a silicon interposer beside the GPU compute die, delivering multiple terabytes per second of memory bandwidth.",
    "Monsoon winds across South Asia reverse direction seasonally due to differential solar heating between the Tibetan Plateau landmass and the surrounding Indian Ocean waters.",
    "Public-key cryptography using elliptic curves achieves equivalent security to RSA with dramatically shorter key sizes, speeding up TLS handshakes and digital signature verification.",
    "Honeybees communicate the direction and distance of floral nectar sources inside dark hives through the waggle dance, encoding solar azimuth angle and flight duration.",
    "The Panama Canal lifts ocean-going vessels 26 meters above sea level through Gatun Lake using gravity-fed freshwater locks, shortening voyages between the Atlantic and Pacific by thousands of nautical miles.",
    "Dynamic programming solves optimization problems with overlapping subproblems and optimal substructure by memoizing intermediate states, as in sequence alignment and shortest-path algorithms.",
    "Volcanic basaltic lava flows from shield volcanoes like Mauna Loa exhibit low silica viscosity, traveling tens of kilometers in lava tubes and building broad gently sloping edifices.",
    "Root Mean Square Layer Normalization (RMSNorm) rescales hidden activations using only their root-mean-square magnitude without mean centering, delivering comparable training stability with lower compute overhead.",
    "The Magna Carta sealed at Runnymede in 1215 constrained arbitrary royal taxation and affirmed due process principles that shaped constitutional law across the English-speaking world.",
    "Neutron stars form when massive stars undergo core-collapse supernovae, compressing over a solar mass into a sphere roughly 20 kilometers wide stabilized by neutron degeneracy pressure.",
    "Zero-copy memory-mapped I/O (`mmap`) maps file pages directly into a process's virtual address space, eliminating redundant kernel-to-user buffer copies during large model checkpoint loading.",
    "Arctic migratory birds such as the Arctic tern complete annual pole-to-pole migrations exceeding 70,000 kilometers, navigating by Earth's geomagnetic field, star patterns, and coastal landmarks.",
    "Espresso extraction forces hot water near 93 degrees Celsius at roughly 9 bars of pressure through finely ground compacted coffee, emulsifying aromatic oils and forming a stable crema layer.",
    "CUDA Graphs capture an entire sequence of GPU kernel launches and memory copies into an executable dependency graph, eliminating per-kernel CPU launch latency on repetitive inference steps.",
    "The Amazon rainforest basin generates a substantial fraction of its own rainfall via evapotranspiration, recycling atmospheric moisture across South America in flying rivers.",
    "Garbage collectors with generational hypotheses segregate short-lived nursery objects from long-lived tenured heaps so minor collections reclaim transient allocations in microseconds.",
    "Acoustic pianos produce sound when felt-covered hammers strike tensioned steel strings stretched over a resonant spruce soundboard, allowing continuous dynamic control from pianissimo to fortissimo.",
    "Symmetric 4-bit group quantization (W4A16) packs eight 4-bit weight nibbles per 32-bit word alongside per-128-element scaling factors, shrinking 8B-parameter LLM weights from 16 GB to under 4.5 GB.",
    "Glacial moraines, U-shaped valleys, and fjords record the erosive power of Pleistocene ice sheets that sculpted high-latitude mountain ranges over tens of thousands of years.",
    "Graph neural networks propagate node representations along edges through iterative message passing and permutation-invariant neighborhood aggregation for molecular property prediction.",
    "The Meiji Restoration of 1868 rapidly modernized Japan's industrial, legal, rail, and educational institutions while abolishing the feudal Tokugawa shogunate.",
    "Doppler radar measures frequency shifts in reflected microwave pulses to estimate radial wind velocities inside severe thunderstorms and detect mesocyclone rotation.",
    "Log-Structured Merge-trees (LSM-trees) turn random database writes into sequential sorted-string table flushes with background compaction, delivering high write throughput on SSDs.",
    "Human circadian rhythms are synchronized to the 24-hour light-dark cycle by melanopsin-expressing retinal ganglion cells projecting to the suprachiasmatic nucleus in the hypothalamus.",
    "SwiGLU feed-forward blocks combine a SiLU-activated gating projection with a parallel linear up-projection before down-projection, consistently outperforming standard ReLU MLPs in large language models.",
    "Ancient Roman concrete mixed volcanic pozzolana ash with slaked lime and seawater, forming interlocking tobermorite crystals that self-heal microcracks over millennia.",
    "Fast Fourier Transform (FFT) algorithms factor discrete Fourier transforms recursively into O(N log N) butterfly operations, powering audio compression, spectral analysis, and wireless OFDM modulation.",
    "Keystone predators such as sea otters regulate kelp forest ecosystems by controlling herbivorous sea urchin populations that would otherwise overgraze kelp beds into urchin barrens.",
    "Continuous batching with PagedAttention eliminates KV-cache fragmentation by storing token keys and values in fixed-size non-contiguous physical memory blocks mapped per sequence.",
    "The Antarctic Circumpolar Current flows unobstructed clockwise around Antarctica, driving global thermohaline ocean circulation and thermally isolating the Antarctic ice sheet.",
]

assert len(CORPUS_64) == 64

QUERIES_5 = [
    ("How does FlashAttention-2 avoid quadratic HBM memory usage during attention?", 0),
    ("How does CRISPR-Cas9 locate and cut a specific DNA sequence?", 2),
    ("How does the Raft consensus protocol maintain replicated log safety across node failures?", 4),
    ("Where does the James Webb Space Telescope orbit and how does it stay cold?", 6),
    ("How does IVF-SQ8 compress high-dimensional vectors for fast GPU nearest neighbor search?", 8),
]

TASK_INSTRUCT = "Given a web search query, retrieve relevant passages that answer the query"
RERANK_SYS = (
    "<|im_start|>system\n"
    'Judge whether the Document meets the requirements based on the Query and the Instruct provided. Note that the answer can only be "yes" or "no".'
    "<|im_end|>\n<|im_start|>user\n"
)
RERANK_TAIL = "<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"


def prepare_data(embed_dir: str, rerank_dir: str, out_dir: str):
    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    te = Qwen3BPETokenizer(embed_dir)
    tr = Qwen3BPETokenizer(rerank_dir)

    yes_id = tr.token_id("yes")
    no_id = tr.token_id("no")

    # 1. Tokenize 64 passages + 5 queries for Qwen3-Embedding-8B
    embed_seqs = []
    for doc in CORPUS_64:
        embed_seqs.append(te.encode(doc, append_eos=True))
    for qtext, _ in QUERIES_5:
        qfmt = f"Instruct: {TASK_INSTRUCT}\nQuery:{qtext}"
        embed_seqs.append(te.encode(qfmt, append_eos=True))

    with open(out / "embed_tokens.txt", "w") as f:
        for seq in embed_seqs:
            f.write(" ".join(str(x) for x in seq) + "\n")

    # 2. Tokenize Shared-Prefix + 64 candidate suffixes for each of the 5 queries for Qwen3-Reranker-8B
    # Prefix ends right after "\n" before "<Document>: " so prefix_ids + suffix_ids == full_ids!
    rerank_meta = {"yes_id": yes_id, "no_id": no_id, "queries": []}
    for qi, (qtext, target_doc) in enumerate(QUERIES_5):
        pfx_str = f"{RERANK_SYS}<Instruct>: {TASK_INSTRUCT}\n<Query>: {qtext}\n"
        pfx_ids = tr.encode(pfx_str, append_eos=False)
        suf_list = []
        exact_split_ok = True
        for doc in CORPUS_64:
            suf_str = f"<Document>: {doc}{RERANK_TAIL}"
            s_ids = tr.encode(suf_str, append_eos=False)
            full_ids = tr.encode(pfx_str + suf_str, append_eos=False)
            if pfx_ids + s_ids != full_ids:
                exact_split_ok = False
            suf_list.append(s_ids)
        assert exact_split_ok, f"Query {qi}: prefix/suffix BPE boundary mismatch!"
        with open(out / f"rerank_q{qi}_prefix.txt", "w") as f:
            f.write(" ".join(str(x) for x in pfx_ids) + "\n")
        with open(out / f"rerank_q{qi}_suffixes.txt", "w") as f:
            for s_ids in suf_list:
                f.write(" ".join(str(x) for x in s_ids) + "\n")
        rerank_meta["queries"].append({
            "idx": qi,
            "query": qtext,
            "target_doc": target_doc,
            "prefix_len": len(pfx_ids),
            "avg_suffix_len": sum(len(s) for s in suf_list) / len(suf_list),
        })

    with open(out / "meta.json", "w") as f:
        json.dump(
            {
                "n_docs": len(CORPUS_64),
                "n_queries": len(QUERIES_5),
                "embed_lens": [len(s) for s in embed_seqs],
                "rerank": rerank_meta,
            },
            f,
            indent=2,
        )
    print(
        f"[PREPARE] Wrote {len(embed_seqs)} embed seqs & 5x64 exact-split rerank seqs "
        f"(yes={yes_id}, no={no_id}) to {out}"
    )


# ---------------------------------------------------------------------------
# Pure-PyTorch Safetensors Sharded Loader + Exact Qwen3-8B Model
# ---------------------------------------------------------------------------

def load_safetensors_dir(ckpt_dir: str, device: str = "cuda"):
    import torch

    p = Path(ckpt_dir)
    idx_path = p / "model.safetensors.index.json"
    if idx_path.is_file():
        with open(idx_path) as f:
            wmap = json.load(f)["weight_map"]
        shard_files = sorted(set(wmap.values()))
    else:
        shard_files = ["model.safetensors"]

    dtype_map = {
        "BF16": (torch.bfloat16, 2),
        "F16": (torch.float16, 2),
        "F32": (torch.float32, 4),
    }
    tensors = {}
    for sf in shard_files:
        fpath = p / sf
        with open(fpath, "rb") as f:
            hlen = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(hlen).decode("utf-8"))
            data_off = 8 + hlen
            mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
            try:
                for name, meta in hdr.items():
                    if name == "__metadata__":
                        continue
                    dt, _ = dtype_map[meta["dtype"]]
                    b0, b1 = meta["data_offsets"]
                    t = torch.frombuffer(mm, dtype=dt, count=(b1 - b0) // dt.itemsize, offset=data_off + b0)
                    tensors[name] = t.view(meta["shape"]).to(device=device, dtype=torch.bfloat16, copy=True)
            finally:
                mm.close()
    return tensors


def build_qwen3_module(ckpt_dir: str, with_yes_no=None, device="cuda"):
    import torch
    import torch.nn as nn
    import torch.nn.functional as F

    with open(Path(ckpt_dir) / "config.json") as f:
        cfg = json.load(f)
    weights = load_safetensors_dir(ckpt_dir, device=device)
    pfx = "model." if "model.embed_tokens.weight" in weights else ""

    class RMSNorm(nn.Module):
        def __init__(self, w, eps):
            super().__init__()
            self.weight = nn.Parameter(w, requires_grad=False)
            self.eps = eps

        def forward(self, x):
            xf = x.float()
            inv = torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + self.eps)
            return (xf * inv).to(x.dtype) * self.weight

    class Qwen3Layer(nn.Module):
        def __init__(self, l_idx):
            super().__init__()
            lp = f"{pfx}layers.{l_idx}."
            self.n_heads = cfg["num_attention_heads"]
            self.n_kv = cfg["num_key_value_heads"]
            self.head_dim = cfg["head_dim"]
            self.input_norm = RMSNorm(weights.pop(lp + "input_layernorm.weight"), cfg["rms_norm_eps"])
            self.post_norm = RMSNorm(weights.pop(lp + "post_attention_layernorm.weight"), cfg["rms_norm_eps"])
            self.q_norm = RMSNorm(weights.pop(lp + "self_attn.q_norm.weight"), cfg["rms_norm_eps"])
            self.k_norm = RMSNorm(weights.pop(lp + "self_attn.k_norm.weight"), cfg["rms_norm_eps"])
            self.qkv = nn.Parameter(
                torch.cat(
                    [
                        weights.pop(lp + "self_attn.q_proj.weight"),
                        weights.pop(lp + "self_attn.k_proj.weight"),
                        weights.pop(lp + "self_attn.v_proj.weight"),
                    ],
                    dim=0,
                ),
                requires_grad=False,
            )
            self.o_proj = nn.Parameter(weights.pop(lp + "self_attn.o_proj.weight"), requires_grad=False)
            self.gate_up = nn.Parameter(
                torch.cat(
                    [
                        weights.pop(lp + "mlp.gate_proj.weight"),
                        weights.pop(lp + "mlp.up_proj.weight"),
                    ],
                    dim=0,
                ),
                requires_grad=False,
            )
            self.down_proj = nn.Parameter(weights.pop(lp + "mlp.down_proj.weight"), requires_grad=False)
            self.q_w = self.n_heads * self.head_dim
            self.kv_w = self.n_kv * self.head_dim
            self.ffn = cfg["intermediate_size"]

        def forward(self, x, cos, sin, attn_mask=None):
            B, S, D = x.shape
            h = self.input_norm(x)
            qkv = F.linear(h, self.qkv)
            q, k, v = torch.split(qkv, [self.q_w, self.kv_w, self.kv_w], dim=-1)
            q = self.q_norm(q.view(B, S, self.n_heads, self.head_dim))
            k = self.k_norm(k.view(B, S, self.n_kv, self.head_dim))
            v = v.view(B, S, self.n_kv, self.head_dim)
            # Apply RoPE in FP32 matching HF Qwen3
            q1, q2 = q[..., : self.head_dim // 2].float(), q[..., self.head_dim // 2 :].float()
            k1, k2 = k[..., : self.head_dim // 2].float(), k[..., self.head_dim // 2 :].float()
            q = torch.cat([q1 * cos - q2 * sin, q2 * cos + q1 * sin], dim=-1).to(x.dtype)
            k = torch.cat([k1 * cos - k2 * sin, k2 * cos + k1 * sin], dim=-1).to(x.dtype)
            q = q.transpose(1, 2)
            k = k.transpose(1, 2)
            v = v.transpose(1, 2)
            if self.n_heads != self.n_kv:
                rep = self.n_heads // self.n_kv
                k = k.repeat_interleave(rep, dim=1)
                v = v.repeat_interleave(rep, dim=1)
            if attn_mask is None:
                o = F.scaled_dot_product_attention(q, k, v, is_causal=True)
            else:
                o = F.scaled_dot_product_attention(q, k, v, attn_mask=attn_mask)
            o = o.transpose(1, 2).contiguous().view(B, S, self.q_w)
            x = x + F.linear(o, self.o_proj)
            h2 = self.post_norm(x)
            gu = F.linear(h2, self.gate_up)
            g, u = gu.split(self.ffn, dim=-1)
            x = x + F.linear(F.silu(g) * u, self.down_proj)
            return x

    class Qwen3Model(nn.Module):
        def __init__(self):
            super().__init__()
            self.cfg = cfg
            self.embed = nn.Parameter(weights.pop(pfx + "embed_tokens.weight"), requires_grad=False)
            self.layers = nn.ModuleList([Qwen3Layer(i) for i in range(cfg["num_hidden_layers"])])
            self.norm = RMSNorm(weights.pop(pfx + "norm.weight"), cfg["rms_norm_eps"])
            self.w_yes_no = None
            if with_yes_no is not None:
                lm = weights.pop("lm_head.weight")
                yes_id, no_id = with_yes_no
                self.w_yes_no = nn.Parameter(torch.stack([lm[yes_id], lm[no_id]], dim=0), requires_grad=False)
                del lm
            weights.clear()
            hd = cfg["head_dim"]
            half = hd // 2
            inv_freq = 1.0 / (float(cfg["rope_theta"]) ** (torch.arange(0, half, dtype=torch.float64) * 2.0 / hd))
            pos = torch.arange(0, 4096, dtype=torch.float64)
            freqs = torch.outer(pos, inv_freq)
            self.register_buffer("cos_tab", torch.cos(freqs).float().to(device))
            self.register_buffer("sin_tab", torch.sin(freqs).float().to(device))

        def forward(self, input_ids, pos_ids=None, attn_mask=None):
            B, S = input_ids.shape
            x = F.embedding(input_ids, self.embed)
            if pos_ids is None:
                cos = self.cos_tab[:S].view(1, S, 1, -1)
                sin = self.sin_tab[:S].view(1, S, 1, -1)
            else:
                cos = self.cos_tab[pos_ids].unsqueeze(2)
                sin = self.sin_tab[pos_ids].unsqueeze(2)
            for layer in self.layers:
                x = layer(x, cos, sin, attn_mask=attn_mask)
            return self.norm(x)

        def embed_last_token(self, input_ids, last_pos, pos_ids=None, attn_mask=None):
            h = self.forward(input_ids, pos_ids=pos_ids, attn_mask=attn_mask)
            B = input_ids.shape[0]
            pooled = h[torch.arange(B, device=h.device), last_pos].float()
            return F.normalize(pooled, p=2, dim=-1, eps=1e-12)

        def score_yes_no(self, input_ids, last_pos, pos_ids=None, attn_mask=None):
            h = self.forward(input_ids, pos_ids=pos_ids, attn_mask=attn_mask)
            B = input_ids.shape[0]
            last = h[torch.arange(B, device=h.device), last_pos].float()
            logits = last @ self.w_yes_no.float().T
            return torch.sigmoid(logits[:, 0] - logits[:, 1])

    return Qwen3Model().eval().to(device)


def pad_right_batch(seqs, pad_id=151643, device="cuda"):
    import torch

    B = len(seqs)
    S = max(len(s) for s in seqs)
    ids = torch.full((B, S), pad_id, dtype=torch.long, device=device)
    last_pos = torch.zeros(B, dtype=torch.long, device=device)
    for i, s in enumerate(seqs):
        ids[i, : len(s)] = torch.tensor(s, dtype=torch.long, device=device)
        last_pos[i] = len(s) - 1
    # Right-padded causal mask: valid positions 0..len-1 see j <= i
    pos_ids = torch.arange(S, device=device).unsqueeze(0).expand(B, S)
    return ids, last_pos, pos_ids


def run_benchmarks(args):
    import faiss
    import torch

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.set_grad_enabled(False)

    data_dir = Path(args.data_dir)
    with open(data_dir / "meta.json") as f:
        meta = json.load(f)
    embed_seqs = [
        [int(x) for x in line.strip().split()]
        for line in open(data_dir / "embed_tokens.txt")
        if line.strip()
    ]

    results = {
        "torch_version": torch.__version__,
        "faiss_version": faiss.__version__,
        "gpu": torch.cuda.get_device_name(0),
        "embed_bench": [],
        "ann_bench": [],
        "rerank_bench": [],
        "e2e_rag": {},
    }

    # =========================================================================
    # 1. Qwen3-Embedding-8B BF16 Parity Reference + Throughput Benchmark
    # =========================================================================
    print("=== [PT 2.17] Loading Qwen3-Embedding-8B (BF16, TF32 off) ===")
    t0 = time.perf_counter()
    emb_model = build_qwen3_module(args.embed_dir, with_yes_no=None, device="cuda")
    torch.cuda.synchronize()
    print(f"Loaded Qwen3-Embedding-8B in {(time.perf_counter() - t0):.2f}s")

    # Compute exact per-sequence BF16 embeddings (batch=1 each for zero padding ambiguity!)
    pt_embs = []
    for seq in embed_seqs:
        ids = torch.tensor([seq], dtype=torch.long, device="cuda")
        lp = torch.tensor([len(seq) - 1], dtype=torch.long, device="cuda")
        e = emb_model.embed_last_token(ids, lp)
        pt_embs.append(e[0].cpu().numpy().astype(np.float32))
    pt_embs = np.stack(pt_embs, axis=0)  # [69, 4096]
    pt_embs.tofile(data_dir / "pt_embed_ref.bin")
    doc_embs = pt_embs[:64]
    q_embs = pt_embs[64:]
    sims = q_embs @ doc_embs.T
    pt_top10 = []
    for qi in range(5):
        order = np.argsort(-sims[qi])[:10].tolist()
        pt_top10.append(order)
        print(f"  PT Embed Q{qi} top-3: {order[:3]} (target={QUERIES_5[qi][1]}, sim={sims[qi, order[0]]:.4f})")
    results["pt_embed_top10"] = pt_top10

    # Benchmark PyTorch 2.17 BF16 Eager & torch.compile across B=1,8,32,64,128 x S=128,512
    print("=== [PT 2.17] Benchmarking Qwen3-Embedding-8B Eager & torch.compile ===")
    compiled_emb = None
    try:
        compiled_emb = torch.compile(emb_model.embed_last_token, mode="default")
    except Exception as ex:
        print(f"  torch.compile unavailable: {ex}")

    for S in [128, 512]:
        for B in [1, 8, 32, 64, 128]:
            if B * S > 32768 and S == 512 and B == 128:
                # 65536 tokens x 12288 FFN BF16 fits on 80GB (~6 GB activations), run cleanly!
                pass
            ids = torch.randint(100, 10000, (B, S), dtype=torch.long, device="cuda")
            lp = torch.full((B,), S - 1, dtype=torch.long, device="cuda")
            iters = 10 if B * S <= 8192 else 5
            warmup = 3

            # Eager
            for _ in range(warmup):
                _ = emb_model.embed_last_token(ids, lp)
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(iters):
                _ = emb_model.embed_last_token(ids, lp)
            torch.cuda.synchronize()
            eager_ms = (time.perf_counter() - t0) * 1000.0 / iters

            # torch.compile
            comp_ms = None
            if compiled_emb is not None and B * S <= 16384:
                try:
                    for _ in range(warmup):
                        _ = compiled_emb(ids, lp)
                    torch.cuda.synchronize()
                    t0 = time.perf_counter()
                    for _ in range(iters):
                        _ = compiled_emb(ids, lp)
                    torch.cuda.synchronize()
                    comp_ms = (time.perf_counter() - t0) * 1000.0 / iters
                except Exception:
                    comp_ms = None

            row = {
                "B": B,
                "S": S,
                "eager_ms": round(eager_ms, 3),
                "eager_docs_s": round(B / (eager_ms / 1000.0), 1),
                "eager_tok_s": round((B * S) / (eager_ms / 1000.0), 1),
                "compile_ms": round(comp_ms, 3) if comp_ms else None,
                "compile_docs_s": round(B / (comp_ms / 1000.0), 1) if comp_ms else None,
            }
            results["embed_bench"].append(row)
            print(
                f"  B={B:3d} S={S:3d}: eager={eager_ms:7.2f} ms ({row['eager_docs_s']:8.1f} docs/s, {row['eager_tok_s']:9.1f} tok/s)"
                + (f" | compile={comp_ms:7.2f} ms ({row['compile_docs_s']:8.1f} docs/s)" if comp_ms else "")
            )

    # Free embedder before 1M ANN + reranker benchmarks
    del compiled_emb, emb_model
    torch.cuda.empty_cache()

    # =========================================================================
    # 2. 100K & 1,000,000 x 4096-d Vector Search: PyTorch GPU + FAISS GPU
    # =========================================================================
    print("=== [PT 2.17 + FAISS 1.16 GPU] Benchmarking 100K & 1M x 4096-d Vector Search ===")
    D = 4096
    res = faiss.StandardGpuResources()
    res.setTempMemory(512 * 1024 * 1024)

    for N in [100_000, 1_000_000]:
        nlist = 1024
        nprobe = 32 if N == 100_000 else 32
        torch.manual_seed(42)
        centers = torch.nn.functional.normalize(torch.randn(nlist, D, device="cuda", dtype=torch.float32), dim=-1)
        # Build clustered spherical dataset on GPU in BF16 (1M x 4096 BF16 = 8.0 GiB)
        db_bf16 = torch.empty((N, D), dtype=torch.bfloat16, device="cuda")
        chunk = 50_000
        for off in range(0, N, chunk):
            cur = min(chunk, N - off)
            cids = torch.randint(0, nlist, (cur,), device="cuda")
            v = centers[cids] + 0.04 * torch.randn(cur, D, device="cuda", dtype=torch.float32)
            v = torch.nn.functional.normalize(v, dim=-1)
            db_bf16[off : off + cur] = v.to(torch.bfloat16)
        torch.cuda.synchronize()

        # Queries (Q=256 max)
        q_cids = torch.randint(0, nlist, (256,), device="cuda")
        q_all_f32 = torch.nn.functional.normalize(
            centers[q_cids] + 0.04 * torch.randn(256, D, device="cuda", dtype=torch.float32), dim=-1
        )
        q_all_bf16 = q_all_f32.to(torch.bfloat16)

        # Build FAISS GPU IndexFlatIP (FP16) & IndexIVFScalarQuantizer (SQ8)
        faiss_flat_gpu = None
        faiss_ivf_gpu = None
        try:
            db_f32_cpu = db_bf16.float().cpu().numpy()
            if N == 100_000:
                cfg_flat = faiss.GpuIndexFlatConfig()
                cfg_flat.useFloat16 = True
                faiss_flat_gpu = faiss.GpuIndexFlatIP(res, D, cfg_flat)
                faiss_flat_gpu.add(db_f32_cpu)
            # IVF-SQ8 on GPU
            quantizer = faiss.IndexFlatIP(D)
            cpu_ivf = faiss.IndexIVFScalarQuantizer(
                quantizer, D, nlist, faiss.ScalarQuantizer.QT_8bit_uniform, faiss.METRIC_INNER_PRODUCT
            )
            train_n = min(N, 65536)
            cpu_ivf.train(db_f32_cpu[:train_n])
            cpu_ivf.add(db_f32_cpu)
            co = faiss.GpuClonerOptions()
            co.useFloat16 = True
            faiss_ivf_gpu = faiss.index_cpu_to_gpu(res, 0, cpu_ivf, co)
            faiss_ivf_gpu.nprobe = nprobe
            del db_f32_cpu, cpu_ivf
        except Exception as ex:
            print(f"  FAISS GPU setup warning (N={N}): {ex}")

        for K in [10, 100]:
            for Q in [1, 16, 64, 256]:
                qb = q_all_bf16[:Q]
                qf = q_all_f32[:Q].cpu().numpy()
                iters = 30 if Q <= 16 else 15
                warmup = 5

                # PyTorch GPU exact matmul + topk
                for _ in range(warmup):
                    s = torch.matmul(qb, db_bf16.T).float()
                    vals, idxs = torch.topk(s, K, dim=-1)
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                for _ in range(iters):
                    s = torch.matmul(qb, db_bf16.T).float()
                    vals, idxs = torch.topk(s, K, dim=-1)
                torch.cuda.synchronize()
                pt_ms = (time.perf_counter() - t0) * 1000.0 / iters
                exact_idx = idxs.cpu().numpy()

                # FAISS GPU Flat (FP16) for N=100K
                ff_ms = None
                if faiss_flat_gpu is not None:
                    for _ in range(warmup):
                        faiss_flat_gpu.search(qf, K)
                    torch.cuda.synchronize()
                    t0 = time.perf_counter()
                    for _ in range(iters):
                        faiss_flat_gpu.search(qf, K)
                    torch.cuda.synchronize()
                    ff_ms = (time.perf_counter() - t0) * 1000.0 / iters

                # FAISS GPU IVF-SQ8
                fi_ms = None
                fi_rec = None
                if faiss_ivf_gpu is not None:
                    for _ in range(warmup):
                        _, fi_idx = faiss_ivf_gpu.search(qf, K)
                    torch.cuda.synchronize()
                    t0 = time.perf_counter()
                    for _ in range(iters):
                        _, fi_idx = faiss_ivf_gpu.search(qf, K)
                    torch.cuda.synchronize()
                    fi_ms = (time.perf_counter() - t0) * 1000.0 / iters
                    hits = sum(len(set(exact_idx[i]).intersection(set(fi_idx[i]))) for i in range(Q))
                    fi_rec = hits / (Q * K)

                row = {
                    "N": N,
                    "K": K,
                    "Q": Q,
                    "pt_exact_ms": round(pt_ms, 3),
                    "pt_exact_qps": round(Q / (pt_ms / 1000.0), 1),
                    "faiss_flat_ms": round(ff_ms, 3) if ff_ms else None,
                    "faiss_ivfsq8_ms": round(fi_ms, 3) if fi_ms else None,
                    "faiss_ivfsq8_qps": round(Q / (fi_ms / 1000.0), 1) if fi_ms else None,
                    "faiss_ivfsq8_recall": round(fi_rec, 4) if fi_rec is not None else None,
                }
                results["ann_bench"].append(row)
                print(
                    f"  N={N:7d} K={K:3d} Q={Q:3d}: PT-Exact={pt_ms:6.2f} ms ({row['pt_exact_qps']:8.1f} QPS)"
                    + (f" | FAISS-IVF-SQ8={fi_ms:6.2f} ms ({row['faiss_ivfsq8_qps']:8.1f} QPS, rec={fi_rec:.4f})" if fi_ms else "")
                )

        del db_bf16, faiss_flat_gpu, faiss_ivf_gpu
        torch.cuda.empty_cache()

    # =========================================================================
    # 3. Qwen3-Reranker-8B BF16 Parity Reference + Throughput Benchmark
    # =========================================================================
    print("=== [PT 2.17] Loading Qwen3-Reranker-8B (BF16, TF32 off) ===")
    yes_id = meta["rerank"]["yes_id"]
    no_id = meta["rerank"]["no_id"]
    rr_model = build_qwen3_module(args.rerank_dir, with_yes_no=(yes_id, no_id), device="cuda")
    torch.cuda.synchronize()

    pt_rerank_refs = []
    for qi in range(5):
        pfx = [int(x) for x in open(data_dir / f"rerank_q{qi}_prefix.txt").read().strip().split()]
        sufs = [
            [int(x) for x in line.strip().split()]
            for line in open(data_dir / f"rerank_q{qi}_suffixes.txt")
            if line.strip()
        ]
        # Score Top-32 candidates retrieved by embedder (exact unpadded B=1 each for ground truth!)
        cand_ids = np.argsort(-sims[qi])[:32].tolist()
        scores = []
        for cid in cand_ids:
            full = pfx + sufs[cid]
            ids = torch.tensor([full], dtype=torch.long, device="cuda")
            lp = torch.tensor([len(full) - 1], dtype=torch.long, device="cuda")
            sc = float(rr_model.score_yes_no(ids, lp)[0].item())
            scores.append(sc)
        ranked = [cand_ids[i] for i in np.argsort(-np.array(scores))]
        print(f"  PT Rerank Q{qi} top-3: {ranked[:3]} (target={QUERIES_5[qi][1]}, top1_p={max(scores):.4f})")
        pt_rerank_refs.append({
            "query_idx": qi,
            "target_doc": QUERIES_5[qi][1],
            "cand_ids": cand_ids,
            "scores": scores,
            "top5": ranked[:5],
        })
    with open(data_dir / "pt_rerank_ref.json", "w") as f:
        json.dump(pt_rerank_refs, f, indent=2)

    # Benchmark PyTorch 2.17 BF16 standard batched reranking (K=16, 32, 64 candidates)
    print("=== [PT 2.17] Benchmarking Qwen3-Reranker-8B BF16 ===")
    pfx0 = [int(x) for x in open(data_dir / "rerank_q0_prefix.txt").read().strip().split()]
    sufs0 = [
        [int(x) for x in line.strip().split()]
        for line in open(data_dir / "rerank_q0_suffixes.txt")
        if line.strip()
    ]
    for K in [16, 32, 64]:
        full_batch = [pfx0 + sufs0[i] for i in range(K)]
        ids, lp, pids = pad_right_batch(full_batch, device="cuda")
        # Build exact right-padded causal mask? Standard left-padding uses causal=True directly!
        Smax = ids.shape[1]
        for _ in range(3):
            _ = rr_model.score_yes_no(ids, lp)
        torch.cuda.synchronize()
        iters = 10 if K <= 32 else 5
        t0 = time.perf_counter()
        for _ in range(iters):
            _ = rr_model.score_yes_no(ids, lp)
        torch.cuda.synchronize()
        ms = (time.perf_counter() - t0) * 1000.0 / iters
        row = {"K": K, "Smax": Smax, "pt_ms": round(ms, 3), "pt_pairs_s": round(K / (ms / 1000.0), 1)}
        results["rerank_bench"].append(row)
        print(f"  K={K:2d} (Smax={Smax:3d}): PT-BF16={ms:7.2f} ms ({row['pt_pairs_s']:7.1f} pairs/s)")

    # E2E PyTorch RAG latency summary (Q=1 Embed S=128 + 1M PT-Exact Search K=32 + Rerank Top-32)
    pt_emb_q1 = next(r["eager_ms"] for r in results["embed_bench"] if r["B"] == 1 and r["S"] == 128)
    pt_1m_q1 = next(r["pt_exact_ms"] for r in results["ann_bench"] if r["N"] == 1_000_000 and r["Q"] == 1 and r["K"] == 100)
    pt_rr_32 = next(r["pt_ms"] for r in results["rerank_bench"] if r["K"] == 32)
    results["e2e_rag"] = {
        "pt_embed_ms": pt_emb_q1,
        "pt_1m_search_ms": pt_1m_q1,
        "pt_rerank_top32_ms": pt_rr_32,
        "pt_total_ms": round(pt_emb_q1 + pt_1m_q1 + pt_rr_32, 3),
        "pt_hits_at_1": sum(1 for r in pt_rerank_refs if r["top5"][0] == r["target_doc"]),
    }
    print(f"=== [PT 2.17] E2E RAG Total = {results['e2e_rag']['pt_total_ms']:.2f} ms (hits@1={results['e2e_rag']['pt_hits_at_1']}/5) ===")

    with open(args.out_json, "w") as f:
        json.dump(results, f, indent=2)
    print(f"Wrote PyTorch reference & benchmarks to {args.out_json}")


def _load_f32_tensor(path: Path):
    if path.suffix == ".safetensors":
        with open(path, "rb") as f:
            hlen = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(hlen).decode("utf-8"))
            meta = next(v for k, v in hdr.items() if k != "__metadata__")
            b0, b1 = meta["data_offsets"]
            f.seek(8 + hlen + b0)
            arr = np.frombuffer(f.read(b1 - b0), dtype=np.float32)
            return arr.reshape(meta["shape"])
    return np.fromfile(path, dtype=np.float32).reshape(-1, 4096)


def verify_parity(args):
    from scipy.stats import spearmanr

    data_dir = Path(args.data_dir)
    pt_emb = _load_f32_tensor(data_dir / "pt_embed_ref.bin")
    bf_path = data_dir / "alien_embed_bf16.safetensors"
    w4_path = data_dir / "alien_embed_w4.safetensors"
    al_bf16 = _load_f32_tensor(bf_path if bf_path.is_file() else data_dir / "alien_embed_bf16.bin")
    al_w4 = _load_f32_tensor(w4_path if w4_path.is_file() else data_dir / "alien_embed_w4.bin")

    def embed_stats(ref, cand, label):
        cos = np.sum(ref * cand, axis=-1) / (np.linalg.norm(ref, axis=-1) * np.linalg.norm(cand, axis=-1))
        rel = np.linalg.norm(ref - cand, axis=-1) / np.linalg.norm(ref, axis=-1)
        s_ref = ref[64:] @ ref[:64].T
        s_cnd = cand[64:] @ cand[:64].T
        top10_agree = 0
        for qi in range(5):
            r10 = np.argsort(-s_ref[qi])[:10].tolist()
            c10 = np.argsort(-s_cnd[qi])[:10].tolist()
            if r10 == c10:
                top10_agree += 1
        print(
            f"[PARITY {label}] min_cos={cos.min():.6f} mean_cos={cos.mean():.6f} "
            f"max_rel_L2={rel.max():.6f} top10_exact={top10_agree}/5"
        )
        return {
            "min_cos": float(cos.min()),
            "mean_cos": float(cos.mean()),
            "max_rel_L2": float(rel.max()),
            "top10_exact_queries": int(top10_agree),
        }

    st_bf = embed_stats(pt_emb, al_bf16, "Embed-BF16")
    st_w4 = embed_stats(pt_emb, al_w4, "Embed-W4A16")

    pt_rr = json.load(open(data_dir / "pt_rerank_ref.json"))
    al_rr = json.load(open(data_dir / "alien_rerank_out.json"))

    max_err = 0.0
    min_sp = 1.0
    top5_exact = 0
    hits1 = 0
    for pr, ar in zip(pt_rr, al_rr):
        ps = np.array(pr["scores"], dtype=np.float64)
        as_ = np.array(ar["scores"], dtype=np.float64)
        err = float(np.max(np.abs(ps - as_)))
        sp = float(spearmanr(ps, as_).statistic)
        max_err = max(max_err, err)
        min_sp = min(min_sp, sp)
        a_ranked = [ar["cand_ids"][i] for i in np.argsort(-as_)]
        if a_ranked[:5] == pr["top5"]:
            top5_exact += 1
        if a_ranked[0] == pr["target_doc"]:
            hits1 += 1
        print(
            f"  Rerank Q{pr['query_idx']}: max_prob_err={err:.6f} spearman={sp:.6f} "
            f"PT_top3={pr['top5'][:3]} Alien_top3={a_ranked[:3]} target={pr['target_doc']}"
        )

    out = {
        "embed_bf16": st_bf,
        "embed_w4": st_w4,
        "rerank": {
            "max_prob_err": max_err,
            "min_spearman": min_sp,
            "top5_exact_queries": top5_exact,
            "hits_at_1": hits1,
        },
    }
    print(f"[PARITY Rerank-BF16] max_prob_err={max_err:.6f} min_spearman={min_sp:.6f} top5_exact={top5_exact}/5 hits@1={hits1}/5")
    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(out, f, indent=2)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["prepare", "bench", "verify"], required=True)
    ap.add_argument("--embed-dir", default="/tmp/ckpts/qwen3_embed_8b")
    ap.add_argument("--rerank-dir", default="/tmp/ckpts/qwen3_rerank_8b")
    ap.add_argument("--data-dir", default="/tmp/alien-wave5/rag_data")
    ap.add_argument("--out-json", default="/tmp/alien-wave5/pt_rag_results.json")
    args = ap.parse_args()
    if args.mode == "prepare":
        prepare_data(args.embed_dir, args.rerank_dir, args.data_dir)
    elif args.mode == "bench":
        run_benchmarks(args)
    else:
        verify_parity(args)


if __name__ == "__main__":
    main()
