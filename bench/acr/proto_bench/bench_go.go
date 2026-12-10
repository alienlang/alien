// bench/acr/proto_bench/bench_go.go -- Go standard-library arms of the ACR protocol suite.
//
// Servers (print "READY <port> <pid>", serve until SIGTERM or stdin EOF):
//
//	https <cert.pem> <key.pem>     TLS 1.3 (crypto/tls) + net/http HTTP/1.1 POST /echo
//	grpc-tls <cert.pem> <key.pem>  net/http HTTP/2 over TLS 1.3 (ALPN h2), gRPC-style unary echo
//	grpc-h2c                       net/http unencrypted HTTP/2 (prior knowledge), same handler
//
// In-process workloads (print one RESULT line):
//
//	raft [n]    three goroutine replicas plus a router goroutine, n serial commits (default 1024)
//	scale [n]   n live goroutines held at a barrier, then released and summed (default 100000)
//
// Zero third-party packages: crypto/tls, net/http (with its built-in HTTP/2), channels and goroutines only.
package main

import (
	"bytes"
	"crypto/tls"
	"encoding/binary"
	"encoding/pem"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"os"
	"sort"
	"strconv"
	"strings"
	"time"
)

func fatalf(format string, args ...any) {
	fmt.Fprintf(os.Stderr, "bench_go FAIL: "+format+"\n", args...)
	os.Exit(1)
}

// ---------------------------------------------------------------------------
// Process measurements shared with the Alien, Erlang and Node arms
// ---------------------------------------------------------------------------

// cpuNs sums the scheduler run time (nanoseconds, user plus system) of every live thread of this process.
func cpuNs() int64 { return procCPUNs("self") }

func procCPUNs(pid string) int64 {
	dir := "/proc/" + pid + "/task"
	ents, err := os.ReadDir(dir)
	if err != nil {
		return 0
	}
	var total int64
	for _, e := range ents {
		b, err := os.ReadFile(dir + "/" + e.Name() + "/schedstat")
		if err != nil {
			continue
		}
		f := strings.Fields(string(b))
		if len(f) > 0 {
			v, _ := strconv.ParseInt(f[0], 10, 64)
			total += v
		}
	}
	return total
}

// vmHWMKb reads the process peak resident set size in KiB.
func vmHWMKb() int64 { return procVmHWMKb("self") }

func procVmHWMKb(pid string) int64 {
	b, err := os.ReadFile("/proc/" + pid + "/status")
	if err != nil {
		return 0
	}
	for _, line := range strings.Split(string(b), "\n") {
		if strings.HasPrefix(line, "VmHWM:") {
			f := strings.Fields(line[6:])
			if len(f) > 0 {
				v, _ := strconv.ParseInt(f[0], 10, 64)
				return v
			}
		}
	}
	return 0
}

// ---------------------------------------------------------------------------
// Servers
// ---------------------------------------------------------------------------

func listenLoopback() net.Listener {
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		fatalf("listen: %v", err)
	}
	return ln
}

// announce prints the bound port and pid, then exits the process when the runner closes stdin.
func announce(ln net.Listener) {
	fmt.Printf("READY %d %d\n", ln.Addr().(*net.TCPAddr).Port, os.Getpid())
	go func() {
		_, _ = io.Copy(io.Discard, os.Stdin)
		os.Exit(0)
	}()
}

func tlsConfig(certFile, keyFile string, protos []string) *tls.Config {
	crt, err := tls.LoadX509KeyPair(certFile, keyFile)
	if err != nil {
		fatalf("load key pair: %v", err)
	}
	return &tls.Config{Certificates: []tls.Certificate{crt}, MinVersion: tls.VersionTLS13,
		MaxVersion: tls.VersionTLS13, NextProtos: protos}
}

// echoHandler returns the POST /echo body unchanged as text/plain.
func echoHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost || r.URL.Path != "/echo" {
		http.Error(w, "not found", http.StatusNotFound)
		return
	}
	body, err := io.ReadAll(io.LimitReader(r.Body, 1<<20))
	if err != nil {
		http.Error(w, "bad request", http.StatusBadRequest)
		return
	}
	h := w.Header()
	h.Set("Content-Type", "text/plain")
	h.Set("Content-Length", strconv.Itoa(len(body)))
	_, _ = w.Write(body)
}

// decodeGrpcID parses one uncompressed gRPC frame holding a Protobuf message whose field 1 is a varint.
func decodeGrpcID(body []byte) (uint64, bool) {
	if len(body) < 7 || body[0] != 0 || int(binary.BigEndian.Uint32(body[1:5])) != len(body)-5 || body[5] != 0x08 {
		return 0, false
	}
	v, n := binary.Uvarint(body[6:])
	if n <= 0 || 6+n != len(body) {
		return 0, false
	}
	return v, true
}

// encodeGrpcID builds the gRPC frame of a Protobuf message with varint field 1 set to id.
func encodeGrpcID(id uint64) []byte {
	var msg [11]byte
	msg[0] = 0x08
	n := 1 + binary.PutUvarint(msg[1:], id)
	out := make([]byte, 5+n)
	binary.BigEndian.PutUint32(out[1:5], uint32(n))
	copy(out[5:], msg[:n])
	return out
}

// grpcHandler answers bench.Echo/Unary with the decoded ID re-encoded, then a grpc-status trailer.
func grpcHandler(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Content-Type", "application/grpc")
	if r.Method != http.MethodPost || r.URL.Path != "/bench.Echo/Unary" ||
		!strings.HasPrefix(r.Header.Get("Content-Type"), "application/grpc") {
		h.Set("Grpc-Status", "12")
		w.WriteHeader(http.StatusOK)
		return
	}
	body, err := io.ReadAll(io.LimitReader(r.Body, 1<<20))
	id, ok := decodeGrpcID(body)
	if err != nil || !ok {
		h.Set("Grpc-Status", "3")
		w.WriteHeader(http.StatusOK)
		return
	}
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write(encodeGrpcID(id))
	h.Set(http.TrailerPrefix+"Grpc-Status", "0")
}

func quietLog() *log.Logger { return log.New(io.Discard, "", 0) }

func cmdHTTPS(args []string) {
	if len(args) < 2 {
		fatalf("usage: https <cert.pem> <key.pem>")
	}
	ln := listenLoopback()
	srv := &http.Server{Handler: http.HandlerFunc(echoHandler), ErrorLog: quietLog(),
		TLSConfig:    tlsConfig(args[0], args[1], []string{"http/1.1"}),
		TLSNextProto: map[string]func(*http.Server, *tls.Conn, http.Handler){}}
	announce(ln)
	fatalf("serve: %v", srv.ServeTLS(ln, "", ""))
}

// pskClient isolates the ticket cache per issuer and pins the fixture certificate, even if it has no SAN.
func pskClient(certPath string) *http.Client {
	cert, err := os.ReadFile(certPath)
	if err != nil {
		fatalf("read PSK certificate: %v", err)
	}
	pin, _ := pem.Decode(cert)
	if pin == nil || pin.Type != "CERTIFICATE" {
		fatalf("missing PSK certificate")
	}
	cfg := &tls.Config{
		MinVersion: tls.VersionTLS13, MaxVersion: tls.VersionTLS13, NextProtos: []string{"http/1.1"},
		CurvePreferences: []tls.CurveID{tls.X25519}, ClientSessionCache: tls.NewLRUClientSessionCache(1),
		InsecureSkipVerify: true, // VerifyConnection replaces DNS/CA verification with an exact certificate pin.
		VerifyConnection: func(s tls.ConnectionState) error {
			if len(s.PeerCertificates) == 0 || !bytes.Equal(s.PeerCertificates[0].Raw, pin.Bytes) {
				return fmt.Errorf("PSK fixture certificate pin does not match")
			}
			return nil
		},
	}
	return &http.Client{Timeout: 10 * time.Second,
		Transport:     &http.Transport{DisableKeepAlives: true, TLSClientConfig: cfg},
		CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
}

// pskRoundTrip validates the body, TLS version and resumed flag on the new connection.
func pskRoundTrip(c *http.Client, url string, id int, mustResume bool) (int64, uint16, bool) {
	payload := strconv.Itoa(id)
	start := time.Now()
	r, err := c.Post(url, "text/plain", strings.NewReader(payload))
	if err != nil {
		fatalf("PSK request: %v", err)
	}
	body, err := io.ReadAll(io.LimitReader(r.Body, int64(len(payload)+1)))
	closeErr := r.Body.Close()
	elapsed := time.Since(start).Nanoseconds()
	if err != nil || closeErr != nil || r.StatusCode != http.StatusOK || string(body) != payload || r.TLS == nil ||
		r.TLS.Version != tls.VersionTLS13 || (mustResume && !r.TLS.DidResume) {
		fatalf("PSK reply mismatch or full handshake for ID %d", id)
	}
	return elapsed, r.TLS.CipherSuite, r.TLS.DidResume
}

// cmdPSKLoad warms all issuers before opening the timed barrier and accounts only verified replies.
func cmdPSKLoad(args []string) {
	if len(args) != 6 {
		fatalf("usage: https-psk-load <port> <server-pid> <cert.pem> <clients> <requests> <warm>")
	}
	port, pid, cert := args[0], args[1], args[2]
	portNum, portErr := strconv.Atoi(port)
	pidNum, pidErr := strconv.Atoi(pid)
	clients, clientErr := strconv.Atoi(args[3])
	requests, reqErr := strconv.Atoi(args[4])
	warm, warmErr := strconv.Atoi(args[5])
	if clientErr != nil || reqErr != nil || warmErr != nil || portErr != nil || pidErr != nil ||
		clients <= 0 || requests <= 0 || warm <= 0 || portNum <= 0 || portNum > 65535 || pidNum <= 0 {
		fatalf("invalid PSK sample dimensions or server address")
	}
	url := "https://127.0.0.1:" + port + "/echo"
	ready, start := make(chan struct{}), make(chan struct{})
	type sample struct {
		sum     int64
		lats    []int64
		cipher  uint16
		resumed int
	}
	done := make(chan sample)
	for i := 0; i < clients; i++ {
		go func(first int) {
			c := pskClient(cert)
			for j := 0; j < warm; j++ {
				pskRoundTrip(c, url, first, false)
			}
			ready <- struct{}{}
			<-start
			s := sample{lats: make([]int64, requests)}
			for j := range s.lats {
				lat, cipher, resumed := pskRoundTrip(c, url, first+j, true)
				if s.cipher != 0 && s.cipher != cipher {
					fatalf("unexpected PSK cipher change")
				}
				s.lats[j], s.cipher = lat, cipher
				if resumed {
					s.resumed++
				}
				s.sum += int64(first + j)
			}
			done <- s
		}(i*requests + 1)
	}
	for i := 0; i < clients; i++ {
		<-ready
	}
	c0 := procCPUNs(pid)
	t0 := time.Now()
	close(start)
	n := clients * requests
	lats := make([]int64, 0, n)
	var sum int64
	var cipher uint16
	resumed := 0
	for i := 0; i < clients; i++ {
		s := <-done
		lats = append(lats, s.lats...)
		sum += s.sum
		resumed += s.resumed
		if cipher != 0 && cipher != s.cipher {
			fatalf("unexpected PSK cipher change")
		}
		cipher = s.cipher
	}
	elapsed, cpu := time.Since(t0).Nanoseconds(), procCPUNs(pid)-c0
	sort.Slice(lats, func(i, j int) bool { return lats[i] < lats[j] })
	fmt.Printf("RESULT workload=https-psk n=%d elapsed_ns=%d checksum=%d p50_ns=%d p99_ns=%d srv_cpu_ns=%d srv_vmhwm_kb=%d tls_cipher=%d psk_resumed=%d\n",
		n, elapsed, sum, lats[(n*50+99)/100-1], lats[(n*99+99)/100-1], cpu, procVmHWMKb(pid), cipher, resumed)
}

func cmdGrpcTLS(args []string) {
	if len(args) < 2 {
		fatalf("usage: grpc-tls <cert.pem> <key.pem>")
	}
	ln := listenLoopback()
	srv := &http.Server{Handler: http.HandlerFunc(grpcHandler), ErrorLog: quietLog(),
		TLSConfig: tlsConfig(args[0], args[1], []string{"h2"})}
	announce(ln)
	fatalf("serve: %v", srv.ServeTLS(ln, "", ""))
}

func cmdGrpcH2C() {
	ln := listenLoopback()
	var protos http.Protocols
	protos.SetUnencryptedHTTP2(true)
	srv := &http.Server{Handler: http.HandlerFunc(grpcHandler), ErrorLog: quietLog(), Protocols: &protos}
	announce(ln)
	fatalf("serve: %v", srv.Serve(ln))
}

// ---------------------------------------------------------------------------
// Raft: the protocol and message flow of lib/acr_raft.aln with goroutines and channels
// ---------------------------------------------------------------------------

const (
	raftTickMs       = 25
	raftMaxBatch     = 128
	raftCompactAfter = 256
)

type role uint8

const (
	follower role = iota
	candidate
	leader
)

type command struct {
	tag            byte // 'p' put, 'd' delete, 'c' compare-and-set, 'n' no-op
	key, val, nval string
}

type logEntry struct {
	term, index int64
	cmd         command
}

type rpcKind uint8

const (
	rpcVoteReq rpcKind = iota
	rpcVoteResp
	rpcAppendReq
	rpcAppendResp
	rpcSnapReq
	rpcSnapResp
)

type rpc struct {
	kind                                   rpcKind
	term, lastIndex, lastTerm              int64
	granted, success                       bool
	prevIndex, prevTerm, leaderCommit, rnd int64
	matchIdx                               int64
	entries                                []logEntry
	kv                                     map[string]string // InstallSnapshot payload, never mutated
}

type replyKind uint8

const (
	resBool replyKind = iota
	resNotLeader
	resRef
	resLeader
	resState
)

type nodeState struct {
	term, lastIndex, commitIndex, lastApplied int64
	role                                      role
	kv                                        map[string]string
}

type reply struct {
	kind  replyKind
	ref   int64
	ok    bool
	val   int64
	state *nodeState
}

type nodeMsgKind uint8

const (
	nmRPC nodeMsgKind = iota
	nmClient
	nmInspect
	nmTick
	nmStop
)

type nodeMsg struct {
	kind    nodeMsgKind
	from    int
	r       rpc
	replyTo chan reply
	ref     int64
	cmd     command
}

type routerMsgKind uint8

const (
	rmAttach routerMsgKind = iota
	rmRPC
	rmRole
	rmNewRef
	rmClient
	rmInspect
	rmLeader
	rmStop
)

type routerMsg struct {
	kind     routerMsgKind
	from, to int
	r        rpc
	term     int64
	role     role
	replyTo  chan reply
	ref      int64
	cmd      command
	nodes    []chan nodeMsg
}

type pendWrite struct {
	term    int64
	replyTo chan reply
	ref     int64
}

type raftNode struct {
	id, n                    int
	router                   chan routerMsg
	inbox                    chan nodeMsg
	term                     int64
	role                     role
	votedFor                 int
	log                      []logEntry // indices snapIndex+1 .. lastIndex
	snapIndex, snapTerm      int64
	lastIndex, lastTerm      int64
	commitIndex, lastApplied int64
	kv, snapKV               map[string]string
	nextIndex, matchIndex    []int64
	votes                    []bool
	leaderHint               int
	round                    int64
	acked                    []int64
	pendW                    map[int64]pendWrite
	idle                     int
	stopTick                 chan struct{}
}

func majority(votes, total int) bool { return total > 0 && votes*2 > total }

func (nd *raftNode) termAt(index int64) int64 {
	switch {
	case index < nd.snapIndex:
		return -1
	case index == nd.snapIndex:
		return nd.snapTerm
	case index > nd.lastIndex:
		return -1
	case index == nd.lastIndex:
		return nd.lastTerm
	}
	return nd.log[index-nd.snapIndex-1].term
}

func (nd *raftNode) entryAt(index int64) *logEntry { return &nd.log[index-nd.snapIndex-1] }

func (nd *raftNode) appendEntry(e logEntry) {
	nd.log = append(nd.log, e)
	nd.lastIndex, nd.lastTerm = e.index, e.term
}

func (nd *raftNode) truncateAfter(keep int64) {
	keepTerm := nd.termAt(keep)
	nd.log = nd.log[:keep-nd.snapIndex]
	nd.lastIndex, nd.lastTerm = keep, keepTerm
}

func (nd *raftNode) stepDownIfHigher(t int64) {
	if t > nd.term {
		nd.term, nd.role, nd.votedFor = t, follower, -1
	}
}

func (nd *raftNode) send(to int, r rpc) {
	nd.router <- routerMsg{kind: rmRPC, from: nd.id, to: to, r: r}
}

// applyCommitted applies (lastApplied, commitIndex] and answers the leader's pending writes.
func (nd *raftNode) applyCommitted() {
	for nd.lastApplied < nd.commitIndex {
		idx := nd.lastApplied + 1
		e := nd.entryAt(idx)
		ok := true
		switch e.cmd.tag {
		case 'p':
			nd.kv[e.cmd.key] = e.cmd.val
		case 'd':
			delete(nd.kv, e.cmd.key)
		case 'c':
			if cur, has := nd.kv[e.cmd.key]; has && cur == e.cmd.val {
				nd.kv[e.cmd.key] = e.cmd.nval
			} else {
				ok = false
			}
		}
		nd.lastApplied = idx
		if pw, has := nd.pendW[idx]; has {
			delete(nd.pendW, idx)
			pw.replyTo <- reply{kind: resBool, ref: pw.ref, ok: ok && e.term == pw.term}
		}
	}
}

func (nd *raftNode) clientAppend(cmd command) {
	idx := nd.lastIndex + 1
	nd.appendEntry(logEntry{term: nd.term, index: idx, cmd: cmd})
	nd.nextIndex[nd.id], nd.matchIndex[nd.id] = idx+1, idx
}

func (nd *raftNode) replicateRPC(peer int) rpc {
	ni := nd.nextIndex[peer]
	if ni > nd.lastIndex+1 {
		ni = nd.lastIndex + 1
	}
	if ni <= nd.snapIndex {
		return rpc{kind: rpcSnapReq, term: nd.term, lastIndex: nd.snapIndex, lastTerm: nd.snapTerm,
			kv: nd.snapKV, rnd: nd.round}
	}
	prev := ni - 1
	hi := prev + raftMaxBatch
	if hi > nd.lastIndex {
		hi = nd.lastIndex
	}
	var ents []logEntry
	if hi >= ni {
		ents = make([]logEntry, hi-ni+1)
		copy(ents, nd.log[ni-nd.snapIndex-1:hi-nd.snapIndex])
	}
	return rpc{kind: rpcAppendReq, term: nd.term, prevIndex: prev, prevTerm: nd.termAt(prev),
		entries: ents, leaderCommit: nd.commitIndex, rnd: nd.round}
}

// broadcastAppend sends every peer its owed AppendEntries, sharing one prebuilt RPC for caught-up peers.
func (nd *raftNode) broadcastAppend() {
	fastNI := nd.lastIndex + 1
	fast := rpc{kind: rpcAppendReq, term: nd.term, prevIndex: nd.lastIndex, prevTerm: nd.lastTerm,
		leaderCommit: nd.commitIndex, rnd: nd.round}
	if nd.lastIndex > nd.snapIndex {
		fastNI = nd.lastIndex
		prev := nd.lastIndex - 1
		fast = rpc{kind: rpcAppendReq, term: nd.term, prevIndex: prev, prevTerm: nd.termAt(prev),
			entries: []logEntry{*nd.entryAt(nd.lastIndex)}, leaderCommit: nd.commitIndex, rnd: nd.round}
	}
	for p := 0; p < nd.n; p++ {
		if p == nd.id {
			continue
		}
		ni := nd.nextIndex[p]
		if ni > nd.lastIndex+1 {
			ni = nd.lastIndex + 1
		}
		if ni == fastNI {
			nd.send(p, fast)
		} else {
			nd.send(p, nd.replicateRPC(p))
		}
	}
}

func (nd *raftNode) leaderRound() {
	nd.round++
	nd.broadcastAppend()
}

func (nd *raftNode) maybeWin() {
	votes := 0
	for _, v := range nd.votes {
		if v {
			votes++
		}
	}
	if nd.role != candidate || !majority(votes, nd.n) {
		return
	}
	nd.role = leader
	for p := 0; p < nd.n; p++ {
		nd.nextIndex[p], nd.matchIndex[p], nd.acked[p] = nd.lastIndex+1, 0, 0
	}
	nd.clientAppend(command{tag: 'n'})
	nd.leaderHint = nd.id
	nd.leaderRound()
}

func (nd *raftNode) startElection() {
	nd.term++
	nd.role, nd.votedFor, nd.leaderHint = candidate, nd.id, -1
	for p := range nd.votes {
		nd.votes[p] = p == nd.id
	}
	for p := 0; p < nd.n; p++ {
		if p != nd.id {
			nd.send(p, rpc{kind: rpcVoteReq, term: nd.term, lastIndex: nd.lastIndex, lastTerm: nd.lastTerm})
		}
	}
	nd.maybeWin()
}

func (nd *raftNode) electionTicks() int {
	return 6 + 2*int((int64(nd.id)+3*nd.term)%int64(nd.n))
}

func (nd *raftNode) tick() {
	if nd.role == leader {
		nd.leaderRound()
		return
	}
	nd.idle++
	if nd.idle >= nd.electionTicks() {
		nd.idle = 0
		nd.startElection()
	}
}

func (nd *raftNode) findFigure8Commit(from int64) int64 {
	for idx := from; idx > nd.commitIndex; idx-- {
		if nd.termAt(idx) != nd.term {
			return nd.commitIndex
		}
		count := 0
		for p := 0; p < nd.n; p++ {
			mi := nd.matchIndex[p]
			if p == nd.id {
				mi = nd.lastIndex
			}
			if mi >= idx {
				count++
			}
		}
		if majority(count, nd.n) {
			return idx
		}
	}
	return nd.commitIndex
}

// mergeEntries appends contiguous entries after prev, truncating only on a term conflict above commit.
func (nd *raftNode) mergeEntries(prev int64, ents []logEntry) (int64, bool) {
	expected := prev + 1
	for _, e := range ents {
		if e.index != expected {
			return 0, false
		}
		i := e.index
		switch {
		case i < nd.snapIndex:
		case i == nd.snapIndex:
			if e.term != nd.snapTerm {
				return 0, false
			}
		case i > nd.lastIndex+1:
			return 0, false
		case i == nd.lastIndex+1:
			nd.appendEntry(e)
		case nd.termAt(i) == e.term:
		case i <= nd.commitIndex:
			return 0, false
		default:
			nd.truncateAfter(i - 1)
			nd.appendEntry(e)
		}
		expected++
	}
	return expected - 1, true
}

func (nd *raftNode) onAppendReq(from int, r rpc) {
	cur := nd.term
	ok := false
	if r.term >= nd.term {
		nd.stepDownIfHigher(r.term)
		nd.role = follower
		if r.prevIndex >= 0 && !(r.prevIndex >= nd.snapIndex && nd.termAt(r.prevIndex) != r.prevTerm) {
			lastNew := r.prevIndex
			merged := true
			if len(r.entries) > 0 {
				lastNew, merged = nd.mergeEntries(r.prevIndex, r.entries)
			}
			if merged {
				ok = true
				cand := r.leaderCommit
				if lastNew < cand {
					cand = lastNew
				}
				if cand > nd.commitIndex {
					nd.commitIndex = cand
				}
				nd.applyCommitted()
			}
		}
	}
	match := nd.lastIndex
	if ok {
		match = r.prevIndex + int64(len(r.entries))
	}
	nd.send(from, rpc{kind: rpcAppendResp, term: nd.term, success: ok, matchIdx: match, rnd: r.rnd})
	if r.term >= cur {
		nd.leaderHint, nd.idle = from, 0
	}
}

func (nd *raftNode) onAppendResp(from int, r rpc) {
	cur := nd.term
	switch {
	case r.term > nd.term:
		nd.stepDownIfHigher(r.term)
	case nd.role != leader || r.term < nd.term:
	case r.success:
		old := nd.matchIndex[from]
		m := r.matchIdx
		if m < old {
			m = old
		}
		if m > nd.lastIndex {
			m = nd.lastIndex
		}
		nd.nextIndex[from], nd.matchIndex[from] = m+1, m
		if m > old && m > nd.commitIndex {
			nd.commitIndex = nd.findFigure8Commit(m)
		}
	default:
		next := nd.nextIndex[from] - 1
		if hinted := r.matchIdx + 1; hinted < next {
			next = hinted
		}
		if floor := nd.matchIndex[from] + 1; next < floor {
			next = floor
		}
		if next < 1 {
			next = 1
		}
		nd.nextIndex[from] = next
	}
	nd.applyCommitted()
	if r.term != cur || nd.role != leader {
		return
	}
	if r.rnd > nd.acked[from] {
		nd.acked[from] = r.rnd
	}
	if !r.success || nd.matchIndex[from] < nd.lastIndex {
		nd.send(from, nd.replicateRPC(from))
	}
}

func (nd *raftNode) onRPC(from int, r rpc) {
	switch r.kind {
	case rpcVoteReq:
		granted := false
		if r.term >= nd.term {
			nd.stepDownIfHigher(r.term)
			upToDate := r.lastTerm > nd.lastTerm || (r.lastTerm == nd.lastTerm && r.lastIndex >= nd.lastIndex)
			if (nd.votedFor < 0 || nd.votedFor == from) && upToDate {
				granted = true
				nd.votedFor = from
				if from != nd.id {
					nd.role = follower
				}
			}
		}
		nd.send(from, rpc{kind: rpcVoteResp, term: nd.term, granted: granted})
		if granted {
			nd.idle = 0
		}
	case rpcVoteResp:
		if r.term > nd.term {
			nd.stepDownIfHigher(r.term)
		} else if r.granted && nd.role == candidate && r.term == nd.term {
			nd.votes[from] = true
			nd.maybeWin()
		}
	case rpcAppendReq:
		nd.onAppendReq(from, r)
	case rpcAppendResp:
		nd.onAppendResp(from, r)
	case rpcSnapReq:
		nd.onSnapReq(from, r)
	case rpcSnapResp:
		nd.onSnapResp(from, r)
	}
}

// onSnapReq installs a leader snapshot newer than the local commit point, keeping a matching log suffix.
func (nd *raftNode) onSnapReq(from int, r rpc) {
	cur := nd.term
	ok := false
	if r.term >= nd.term && r.lastIndex > 0 && r.lastTerm >= 0 {
		nd.stepDownIfHigher(r.term)
		nd.role = follower
		ok = true
		if r.lastIndex > nd.commitIndex && r.lastIndex > nd.snapIndex {
			if nd.termAt(r.lastIndex) == r.lastTerm {
				rest := make([]logEntry, nd.lastIndex-r.lastIndex, raftCompactAfter+raftMaxBatch)
				copy(rest, nd.log[r.lastIndex-nd.snapIndex:])
				nd.log = rest
			} else {
				nd.log = nd.log[:0:0]
				nd.lastIndex, nd.lastTerm = r.lastIndex, r.lastTerm
			}
			kv := make(map[string]string, len(r.kv))
			for k, v := range r.kv {
				kv[k] = v
			}
			nd.kv, nd.snapKV = kv, r.kv
			nd.snapIndex, nd.snapTerm = r.lastIndex, r.lastTerm
			nd.commitIndex, nd.lastApplied = r.lastIndex, r.lastIndex
		}
	}
	nd.send(from, rpc{kind: rpcSnapResp, term: nd.term, success: ok, lastIndex: r.lastIndex, rnd: r.rnd})
	if r.term >= cur {
		nd.leaderHint, nd.idle = from, 0
	}
}

// onSnapResp advances a peer past an installed snapshot and keeps replicating any newer entries.
func (nd *raftNode) onSnapResp(from int, r rpc) {
	cur := nd.term
	if r.term > nd.term {
		nd.stepDownIfHigher(r.term)
	} else if nd.role == leader && r.term == nd.term && r.success {
		old := nd.matchIndex[from]
		m := r.lastIndex
		if m < old {
			m = old
		}
		if m > nd.lastIndex {
			m = nd.lastIndex
		}
		nd.nextIndex[from], nd.matchIndex[from] = m+1, m
		if m > old && m > nd.commitIndex {
			nd.commitIndex = nd.findFigure8Commit(m)
		}
	}
	nd.applyCommitted()
	if r.term != cur || nd.role != leader {
		return
	}
	if r.rnd > nd.acked[from] {
		nd.acked[from] = r.rnd
	}
	if nd.matchIndex[from] < nd.lastIndex {
		nd.send(from, nd.replicateRPC(from))
	}
}

func (nd *raftNode) onClient(replyTo chan reply, ref int64, cmd command) {
	if nd.role != leader {
		replyTo <- reply{kind: resNotLeader, ref: ref, val: int64(nd.leaderHint)}
		return
	}
	nd.clientAppend(cmd)
	nd.pendW[nd.lastIndex] = pendWrite{term: nd.term, replyTo: replyTo, ref: ref}
	nd.broadcastAppend()
}

// compact snapshots applied entries once the retained prefix reaches the threshold, as acr_raft does.
func (nd *raftNode) compact() {
	idx := nd.lastApplied
	if idx-nd.snapIndex < raftCompactAfter {
		return
	}
	tm := nd.termAt(idx)
	rest := make([]logEntry, nd.lastIndex-idx, raftCompactAfter+raftMaxBatch)
	copy(rest, nd.log[idx-nd.snapIndex:])
	snap := make(map[string]string, len(nd.kv))
	for k, v := range nd.kv {
		snap[k] = v
	}
	nd.log, nd.snapIndex, nd.snapTerm, nd.snapKV = rest, idx, tm, snap
}

func (nd *raftNode) progress(oldTerm int64, oldRole role) {
	nd.applyCommitted()
	if nd.role != leader && len(nd.pendW) > 0 {
		for idx, pw := range nd.pendW {
			pw.replyTo <- reply{kind: resBool, ref: pw.ref, ok: false}
			delete(nd.pendW, idx)
		}
	}
	nd.compact()
	if nd.term != oldTerm || nd.role != oldRole {
		nd.router <- routerMsg{kind: rmRole, from: nd.id, term: nd.term, role: nd.role}
	}
}

func (nd *raftNode) snapshot() *nodeState {
	kv := make(map[string]string, len(nd.kv))
	for k, v := range nd.kv {
		kv[k] = v
	}
	return &nodeState{term: nd.term, lastIndex: nd.lastIndex, commitIndex: nd.commitIndex,
		lastApplied: nd.lastApplied, role: nd.role, kv: kv}
}

func (nd *raftNode) loop() {
	go func() {
		t := time.NewTicker(raftTickMs * time.Millisecond)
		defer t.Stop()
		for {
			select {
			case <-nd.stopTick:
				return
			case <-t.C:
				nd.inbox <- nodeMsg{kind: nmTick}
			}
		}
	}()
	for m := range nd.inbox {
		oldTerm, oldRole := nd.term, nd.role
		switch m.kind {
		case nmRPC:
			nd.onRPC(m.from, m.r)
		case nmClient:
			nd.onClient(m.replyTo, m.ref, m.cmd)
		case nmInspect:
			m.replyTo <- reply{kind: resState, ref: m.ref, state: nd.snapshot()}
			continue
		case nmTick:
			nd.tick()
		case nmStop:
			close(nd.stopTick)
			return
		}
		nd.progress(oldTerm, oldRole)
	}
}

type raftRouter struct {
	n            int
	nodes        []chan nodeMsg
	alive        []bool
	terms        []int64
	roles        []role
	cachedLeader int
	nextRef      int64
	counter      int64
	forwarded    int64
}

func (rs *raftRouter) refreshLeader() {
	best, bestTerm := -1, int64(-1)
	live := 0
	for _, a := range rs.alive {
		if a {
			live++
		}
	}
	for id := 0; id < rs.n; id++ {
		if rs.alive[id] && rs.roles[id] == leader && majority(live, rs.n) && rs.terms[id] > bestTerm {
			best, bestTerm = id, rs.terms[id]
		}
	}
	rs.cachedLeader = best
}

func (rs *raftRouter) loop(inbox chan routerMsg) {
	for m := range inbox {
		switch m.kind {
		case rmAttach:
			rs.nodes = m.nodes
		case rmRPC:
			if rs.alive[m.from] && rs.alive[m.to] {
				rs.counter++
				rs.forwarded++
				rs.nodes[m.to] <- nodeMsg{kind: nmRPC, from: m.from, r: m.r}
			}
		case rmRole:
			rs.terms[m.from], rs.roles[m.from] = m.term, m.role
			rs.refreshLeader()
		case rmNewRef:
			m.replyTo <- reply{kind: resRef, val: rs.nextRef}
			rs.nextRef++
		case rmClient:
			tgt := m.to
			if tgt < 0 {
				tgt = rs.cachedLeader
			}
			if tgt >= 0 && tgt < rs.n && rs.alive[tgt] {
				rs.nodes[tgt] <- nodeMsg{kind: nmClient, replyTo: m.replyTo, ref: m.ref, cmd: m.cmd}
			} else {
				m.replyTo <- reply{kind: resNotLeader, ref: m.ref, val: -1}
			}
		case rmInspect:
			rs.nodes[m.to] <- nodeMsg{kind: nmInspect, replyTo: m.replyTo, ref: m.ref}
		case rmLeader:
			m.replyTo <- reply{kind: resLeader, ref: m.ref, val: int64(rs.cachedLeader)}
		case rmStop:
			for _, ch := range rs.nodes {
				ch <- nodeMsg{kind: nmStop}
			}
			m.replyTo <- reply{kind: resBool, ref: m.ref, ok: true}
			return
		}
	}
}

type raftClient struct {
	router chan routerMsg
	inbox  chan reply
}

func startCluster(n int) *raftClient {
	router := make(chan routerMsg, 4096)
	rs := &raftRouter{n: n, alive: make([]bool, n), terms: make([]int64, n), roles: make([]role, n),
		cachedLeader: -1, nextRef: 1}
	nodes := make([]chan nodeMsg, n)
	for id := 0; id < n; id++ {
		rs.alive[id] = true
		nd := &raftNode{id: id, n: n, router: router, inbox: make(chan nodeMsg, 4096), votedFor: -1,
			kv: map[string]string{}, snapKV: map[string]string{}, nextIndex: make([]int64, n),
			matchIndex: make([]int64, n), votes: make([]bool, n), leaderHint: -1, acked: make([]int64, n),
			pendW: map[int64]pendWrite{}, stopTick: make(chan struct{})}
		nodes[id] = nd.inbox
		go nd.loop()
	}
	go rs.loop(router)
	router <- routerMsg{kind: rmAttach, nodes: nodes}
	c := &raftClient{router: router, inbox: make(chan reply, 64)}
	c.awaitLeader(3000)
	return c
}

// await returns the reply carrying ref, discarding stale replies, or ok=false after the timeout.
func (c *raftClient) await(ref int64, kind replyKind, timeoutMs int) (reply, bool) {
	deadline := time.NewTimer(time.Duration(timeoutMs) * time.Millisecond)
	defer deadline.Stop()
	for {
		select {
		case r := <-c.inbox:
			if r.ref == ref && (r.kind == kind || kind == resBool && r.kind == resNotLeader) {
				return r, true
			}
		case <-deadline.C:
			return reply{}, false
		}
	}
}

func (c *raftClient) newRef() int64 {
	c.router <- routerMsg{kind: rmNewRef, replyTo: c.inbox}
	for {
		select {
		case r := <-c.inbox:
			if r.kind == resRef {
				return r.val
			}
		case <-time.After(2 * time.Second):
			return -1
		}
	}
}

func (c *raftClient) call(kind routerMsgKind, to int, cmd command, want replyKind, timeoutMs int) (reply, bool) {
	ref := c.newRef()
	if ref < 0 {
		return reply{}, false
	}
	c.router <- routerMsg{kind: kind, to: to, replyTo: c.inbox, ref: ref, cmd: cmd}
	return c.await(ref, want, timeoutMs)
}

func (c *raftClient) leader() int {
	r, ok := c.call(rmLeader, -1, command{}, resLeader, 2000)
	if !ok {
		return -1
	}
	return int(r.val)
}

func (c *raftClient) awaitLeader(timeoutMs int) int {
	for ; ; timeoutMs -= 10 {
		if lid := c.leader(); lid >= 0 || timeoutMs <= 0 {
			return lid
		}
		time.Sleep(10 * time.Millisecond)
	}
}

func (c *raftClient) put(key, val string, budget int) bool {
	for {
		r, ok := c.call(rmClient, -1, command{tag: 'p', key: key, val: val}, resBool, budget)
		if !ok {
			return false
		}
		if r.kind == resNotLeader && budget > 20 {
			time.Sleep(15 * time.Millisecond)
			budget -= 20
			continue
		}
		return r.kind == resBool && r.ok
	}
}

func (c *raftClient) inspect(id int) *nodeState {
	r, ok := c.call(rmInspect, id, command{}, resState, 2000)
	if !ok {
		return nil
	}
	return r.state
}

func (c *raftClient) stop() bool {
	r, ok := c.call(rmStop, -1, command{}, resBool, 2000)
	return ok && r.ok
}

func cmdRaft(args []string) {
	n := int64(1024)
	if len(args) > 0 {
		n, _ = strconv.ParseInt(args[0], 10, 64)
	}
	t0 := time.Now()
	c := startCluster(3)
	lid := c.leader()
	initial := c.inspect(lid)
	if lid < 0 || initial == nil || initial.role != leader || initial.lastIndex != 1 {
		fatalf("raft: no initial leader or wrong startup log")
	}
	t1 := time.Now()
	cpu1 := cpuNs()
	for i := int64(1); i <= n; i++ {
		s := strconv.FormatInt(i, 10)
		if !c.put(s, s, 2000) {
			fatalf("raft: commit failed at %d", i)
		}
	}
	t2 := time.Now()
	cpu2 := cpuNs()
	var sum int64
	for id := 0; id < 3; id++ {
		var st *nodeState
		for budget := 200; ; budget-- {
			st = c.inspect(id)
			if st != nil && st.lastIndex == n+1 && st.commitIndex == n+1 && st.lastApplied == n+1 {
				break
			}
			if budget == 0 {
				fatalf("raft: replica did not converge: %d", id)
			}
			time.Sleep(10 * time.Millisecond)
		}
		want := follower
		if id == lid {
			want = leader
		}
		if st.term != initial.term || st.role != want || int64(len(st.kv)) != n {
			fatalf("raft: unexpected replica state")
		}
		for i := int64(1); i <= n; i++ {
			k := strconv.FormatInt(i, 10)
			if st.kv[k] != k {
				fatalf("raft: wrong value for key %s", k)
			}
			sum += i
		}
	}
	if sum != 3*n*(n+1)/2 || !c.stop() {
		fatalf("raft: checksum or shutdown failed")
	}
	fmt.Printf("RESULT workload=raft n=%d elapsed_ns=%d election_ns=%d checksum=%d cpu_ns=%d vmhwm_kb=%d\n",
		n, t2.Sub(t1).Nanoseconds(), t1.Sub(t0).Nanoseconds(), sum, cpu2-cpu1, vmHWMKb())
}

// ---------------------------------------------------------------------------
// Scale: n goroutines live at a barrier (each with its own mailbox channel), released and summed
// ---------------------------------------------------------------------------

func cmdScale(args []string) {
	n := int64(100000)
	if len(args) > 0 {
		n, _ = strconv.ParseInt(args[0], 10, 64)
	}
	cpu0 := cpuNs()
	t0 := time.Now()
	ready := make(chan struct{}, n)
	results := make(chan int64, n)
	boxes := make([]chan struct{}, n)
	for i := int64(1); i <= n; i++ {
		box := make(chan struct{}, 1)
		boxes[i-1] = box
		go func(id int64) {
			ready <- struct{}{}
			<-box
			results <- id
		}(i)
	}
	for i := int64(0); i < n; i++ {
		<-ready
	}
	t1 := time.Now()
	for _, box := range boxes {
		box <- struct{}{}
	}
	var sum int64
	for i := int64(0); i < n; i++ {
		id := <-results
		if id <= 0 || id > n {
			fatalf("scale: invalid worker ID")
		}
		sum += id
	}
	t2 := time.Now()
	cpu2 := cpuNs()
	if sum != n*(n+1)/2 {
		fatalf("scale: checksum mismatch")
	}
	fmt.Printf("RESULT workload=scale n=%d elapsed_ns=%d spawn_ns=%d barrier_sum_ns=%d vmhwm_kb=%d checksum=%d cpu_ns=%d\n",
		n, t2.Sub(t0).Nanoseconds(), t1.Sub(t0).Nanoseconds(), t2.Sub(t1).Nanoseconds(), vmHWMKb(), sum, cpu2-cpu0)
}

func main() {
	if len(os.Args) < 2 {
		fatalf("usage: bench_go <https|grpc-tls|grpc-h2c|raft|scale> [args...]")
	}
	args := os.Args[2:]
	switch os.Args[1] {
	case "https", "https-psk":
		cmdHTTPS(args)
	case "https-psk-load":
		cmdPSKLoad(args)
	case "grpc-tls":
		cmdGrpcTLS(args)
	case "grpc-h2c":
		cmdGrpcH2C()
	case "raft":
		cmdRaft(args)
	case "scale":
		cmdScale(args)
	default:
		fatalf("unknown subcommand %q", os.Args[1])
	}
}
