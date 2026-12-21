// bench/alien_os/uk_web/uk_wire_probe.go -- Raw-frame wire conformance probe for the pure Typed Alien-S web unikernel.
//
// Hosted Alien has no AF_PACKET socket or TAP ioctl surface, so this boundary probe is Go. It runs inside the
// benchmark's private network namespace, writes hand-built Ethernet frames into the TAP device with an
// AF_PACKET socket (they arrive on the guest's virtio RX ring through vhost-net), and checks every frame the
// guest transmits back: ARP, IPv4/TCP header and checksum validation (malformed or corrupted frames must be
// dropped silently), RST rules, the three-way handshake (MSS option), in-order reassembly of split requests,
// out-of-order and duplicate segments, pipelining, HTTP/1.1 validation (400/404/405/HEAD), RST and challenge
// ACKs, RTO retransmission, FIN in both directions and connection: close. The probe impersonates a host
// (10.0.0.99, 02:00:00:00:00:99) that the namespace's own IP stack does not own, so Linux never answers for it.
//
// Offloads: the socket uses PACKET_VNET_HDR, so every frame carries a virtio_net_hdr. Frames the probe injects
// carry an all-zero header (no checksum flags, no GSO), so the guest must verify their checksums in software even
// when it negotiated GUEST_CSUM. A guest frame with NEEDS_CSUM (the guest asked the device to complete the
// checksum) must have csum_start 34, csum_offset 16 and exactly the folded pseudo-header sum in the TCP checksum
// field; a TSO segment must be TCPv4 GSO with gso_size equal to the MSS the probe offered (the original hdr_len
// is not visible: the kernel rebuilds the header from the socket buffer). Requests injected with NEEDS_CSUM and
// only a pseudo-header seed are served, and dropped when the seed or offset is wrong. With offload=0 every
// guest frame must carry a complete checksum and fit one 1514-byte frame; with offload=1 (the VMM default) a W4
// page must arrive as TSO segments. The W4 page body is compared byte for byte with the bench/web reference
// renderer, and its content-length value must be the fixed 6-byte padded form.
//
// Usage: uk_wire_probe <ifname> <guest-ip> <guest-port> [offload=0|1]; prints one PASS/FAIL line per check and a
// "WIRE-PROBE pass=N fail=M" summary (exit 1 on any failure).
package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"net"
	"os"
	"strconv"
	"strings"
	"syscall"
	"time"
)

var (
	ourMAC   = []byte{0x02, 0, 0, 0, 0, 0x99}
	ourIP    = net.IPv4(10, 0, 0, 99).To4()
	guestIP  net.IP
	guestMAC []byte
	port     uint16
	fd       int
	ifIndex  int
	pass     int
	fail     int
	nextPort uint16 = 40000
	offload         = true
	// lastVH is the virtio_net_hdr of the frame recvFrame returned last.
	lastVH vnetHdr
)

// PACKET_VNET_HDR of linux/if_packet.h and the virtio_net_hdr constants used below.
const (
	packetVnetHdr = 15
	vnetHdrLen    = 10
	vnetNeedsCsum = 1
	vnetGsoTCPv4  = 1
	vnetGsoNone   = 0
)

// vnetHdr is the struct virtio_net_hdr the kernel prepends to every frame on a PACKET_VNET_HDR socket.
type vnetHdr struct {
	flags, gsoType                      byte
	hdrLen, gsoSize, csumStart, csumOff uint16
}

func check(name string, ok bool, why string) {
	if ok {
		pass++
		fmt.Printf("PASS %s\n", name)
	} else {
		fail++
		fmt.Printf("FAIL %s: %s\n", name, why)
	}
}

func csum(b []byte, acc uint32) uint16 {
	for i := 0; i+1 < len(b); i += 2 {
		acc += uint32(b[i])<<8 | uint32(b[i+1])
	}
	if len(b)%2 == 1 {
		acc += uint32(b[len(b)-1]) << 8
	}
	for acc>>16 != 0 {
		acc = acc&0xffff + acc>>16
	}
	return ^uint16(acc)
}

func pseudo(src, dst net.IP, n int) uint32 {
	var acc uint32
	for i := 0; i < 4; i += 2 {
		acc += uint32(src[i])<<8 | uint32(src[i+1])
		acc += uint32(dst[i])<<8 | uint32(dst[i+1])
	}
	return acc + 6 + uint32(n)
}

// seg describes one TCP segment the probe sends.
type seg struct {
	sport, dport uint16
	seq, ack     uint32
	flags        byte
	win          uint16
	opts, data   []byte
	badTCPSum    bool
	badIPSum     bool
	doff         byte // data-offset override in 32-bit words (0 = from the options length)
	ipMod        func(ip []byte)
	dstMAC       []byte
	zeroWin      bool // advertise a zero receive window
}

const (
	fFIN = 1
	fSYN = 2
	fRST = 4
	fPSH = 8
	fACK = 16
)

func frame(s seg) []byte {
	thl := 20 + len(s.opts)
	tcp := make([]byte, thl+len(s.data))
	binary.BigEndian.PutUint16(tcp[0:], s.sport)
	binary.BigEndian.PutUint16(tcp[2:], s.dport)
	binary.BigEndian.PutUint32(tcp[4:], s.seq)
	binary.BigEndian.PutUint32(tcp[8:], s.ack)
	tcp[12] = byte(thl/4) << 4
	if s.doff != 0 {
		tcp[12] = s.doff << 4
	}
	tcp[13] = s.flags
	win := s.win
	if s.zeroWin {
		win = 0
	} else if win == 0 && s.flags&fRST == 0 {
		win = 64240
	}
	binary.BigEndian.PutUint16(tcp[14:], win)
	copy(tcp[20:], s.opts)
	copy(tcp[thl:], s.data)
	sum := csum(tcp, pseudo(ourIP, guestIP, len(tcp)))
	if s.badTCPSum {
		sum ^= 0x5a5a
	}
	binary.BigEndian.PutUint16(tcp[16:], sum)
	ip := make([]byte, 20+len(tcp))
	ip[0] = 0x45
	binary.BigEndian.PutUint16(ip[2:], uint16(len(ip)))
	binary.BigEndian.PutUint16(ip[4:], 0x1234)
	binary.BigEndian.PutUint16(ip[6:], 0x4000)
	ip[8] = 64
	ip[9] = 6
	copy(ip[12:], ourIP)
	copy(ip[16:], guestIP)
	copy(ip[20:], tcp)
	if s.ipMod != nil {
		s.ipMod(ip)
	}
	isum := csum(ip[:int(ip[0]&15)*4], 0)
	if s.badIPSum {
		isum ^= 0x0101
	}
	binary.BigEndian.PutUint16(ip[10:], isum)
	dst := guestMAC
	if s.dstMAC != nil {
		dst = s.dstMAC
	}
	return append(append(append(append([]byte{}, dst...), ourMAC...), 0x08, 0x00), ip...)
}

// send injects frame b with an all-zero virtio_net_hdr (no checksum flags, no GSO).
func send(b []byte) { sendVH(b, 0, 0, 0) }

// sendVH injects frame b with a virtio_net_hdr carrying `flags` and the checksum start/offset (no GSO).
func sendVH(b []byte, flags byte, start, off uint16) {
	sa := &syscall.SockaddrLinklayer{Protocol: htons(syscall.ETH_P_ALL), Ifindex: ifIndex}
	vh := make([]byte, vnetHdrLen)
	vh[0] = flags
	binary.LittleEndian.PutUint16(vh[6:], start)
	binary.LittleEndian.PutUint16(vh[8:], off)
	if err := syscall.Sendto(fd, append(vh, b...), 0, sa); err != nil {
		fmt.Fprintf(os.Stderr, "sendto: %v\n", err)
		os.Exit(1)
	}
}

func htons(v uint16) uint16 { return v<<8 | v>>8 }

// rx is one parsed TCP segment from the guest.
type rx struct {
	sport, dport uint16
	seq, ack     uint32
	flags        byte
	win          uint16
	opts, data   []byte
	ipOK, tcpOK  bool
	partial      bool    // checksum left for the device (NEEDS_CSUM)
	frameLen     int     // Ethernet frame length (above 1514 only for a TSO segment)
	vh           vnetHdr // the frame's virtio_net_hdr
}

// recvFrame returns the next frame the guest sent to our MAC within d, or nil; lastVH holds its virtio_net_hdr.
func recvFrame(d time.Duration) []byte {
	buf := make([]byte, 65600)
	deadline := time.Now().Add(d)
	for time.Now().Before(deadline) {
		tv := syscall.NsecToTimeval(int64(time.Until(deadline)))
		if tv.Sec == 0 && tv.Usec == 0 {
			tv.Usec = 1
		}
		_ = syscall.SetsockoptTimeval(fd, syscall.SOL_SOCKET, syscall.SO_RCVTIMEO, &tv)
		n, _, flags, from, err := syscall.Recvmsg(fd, buf, nil, 0)
		if err != nil {
			continue
		}
		if ll, ok := from.(*syscall.SockaddrLinklayer); ok && ll.Pkttype == syscall.PACKET_OUTGOING {
			continue
		}
		if flags&syscall.MSG_TRUNC != 0 {
			fmt.Fprintf(os.Stderr, "frame truncated (%d bytes)\n", n)
			os.Exit(1)
		}
		if n >= vnetHdrLen+14 && bytes.Equal(buf[vnetHdrLen:vnetHdrLen+6], ourMAC) {
			lastVH = vnetHdr{flags: buf[0], gsoType: buf[1], hdrLen: binary.LittleEndian.Uint16(buf[2:]),
				gsoSize: binary.LittleEndian.Uint16(buf[4:]), csumStart: binary.LittleEndian.Uint16(buf[6:]),
				csumOff: binary.LittleEndian.Uint16(buf[8:])}
			return append([]byte{}, buf[vnetHdrLen:n]...)
		}
	}
	return nil
}

// recvTCP returns the next TCP segment from the guest to sport within d, or nil.
func recvTCP(sport uint16, d time.Duration) *rx {
	deadline := time.Now().Add(d)
	for time.Now().Before(deadline) {
		f := recvFrame(time.Until(deadline))
		if f == nil {
			return nil
		}
		if len(f) < 54 || f[12] != 8 || f[13] != 0 || f[23] != 6 {
			continue
		}
		ip := f[14:]
		ihl := int(ip[0]&15) * 4
		tot := int(binary.BigEndian.Uint16(ip[2:]))
		if tot > len(ip) || ihl < 20 {
			continue
		}
		if tot < ihl+20 {
			continue
		}
		tcp := ip[ihl:tot]
		doff := int(tcp[12]>>4) * 4
		if doff < 20 || doff > len(tcp) {
			continue
		}
		r := &rx{sport: binary.BigEndian.Uint16(tcp[0:]), dport: binary.BigEndian.Uint16(tcp[2:]),
			seq: binary.BigEndian.Uint32(tcp[4:]), ack: binary.BigEndian.Uint32(tcp[8:]), flags: tcp[13],
			win: binary.BigEndian.Uint16(tcp[14:])}
		r.opts = tcp[20:doff]
		r.data = tcp[doff:]
		r.frameLen = len(f)
		r.vh = lastVH
		r.partial = lastVH.flags&vnetNeedsCsum != 0
		r.ipOK = csum(ip[:ihl], 0) == 0
		if r.partial {
			// Device-completed checksum: only valid when offload was negotiated, with the metadata pointing at
			// this TCP checksum and the field holding exactly the folded (uncomplemented) pseudo-header sum.
			r.tcpOK = offload && int(lastVH.csumStart) == 14+ihl && lastVH.csumOff == 16 &&
				binary.BigEndian.Uint16(tcp[16:]) == ^csum(nil, pseudo(guestIP, ourIP, len(tcp)))
		} else {
			r.tcpOK = csum(tcp, pseudo(guestIP, ourIP, len(tcp))) == 0
		}
		if r.dport == sport {
			return r
		}
	}
	return nil
}

// drain discards guest frames for d.
func drain(d time.Duration) {
	for recvFrame(d) != nil {
	}
}

// conn is one probe-side TCP connection.
type conn struct {
	sport    uint16
	snd, rcv uint32
}

func newPort() uint16 {
	nextPort++
	return nextPort
}

// handshake opens a connection (SYN with MSS 1000, SYN-ACK, ACK) and returns it, or nil.
func handshake(name string) *conn { return handshakeMSS(name, 1000) }

// handshakeMSS opens a connection offering MSS mss.
func handshakeMSS(name string, mss uint16) *conn {
	c := &conn{sport: newPort(), snd: 1000000}
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, flags: fSYN, opts: []byte{2, 4, byte(mss >> 8), byte(mss)}}))
	r := recvTCP(c.sport, time.Second)
	if r == nil || r.flags != fSYN|fACK || r.ack != c.snd+1 || !r.ipOK || !r.tcpOK {
		check(name+"/handshake", false, fmt.Sprintf("bad SYN-ACK %+v", r))
		return nil
	}
	c.snd++
	c.rcv = r.seq + 1
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK}))
	return c
}

// request sends data on c and collects in-order response bytes until want bytes or a quiet period.
func (c *conn) request(data string, ack bool) ([]byte, []*rx) {
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(data)}))
	c.snd += uint32(len(data))
	return c.collect(ack, 300*time.Millisecond)
}

func (c *conn) collect(ack bool, quiet time.Duration) ([]byte, []*rx) {
	var out []byte
	var segs []*rx
	for {
		r := recvTCP(c.sport, quiet)
		if r == nil {
			return out, segs
		}
		segs = append(segs, r)
		if r.seq == c.rcv && len(r.data) > 0 {
			out = append(out, r.data...)
			c.rcv += uint32(len(r.data))
		}
		if r.flags&fFIN != 0 && r.seq+uint32(len(r.data)) == c.rcv {
			c.rcv++
		}
		if ack && (len(r.data) > 0 || r.flags&fFIN != 0) {
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK}))
		}
	}
}

func (c *conn) close() {
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fRST}))
}

func allChecksumsOK(segs []*rx) bool {
	for _, s := range segs {
		if !s.ipOK || !s.tcpOK {
			return false
		}
	}
	return true
}

func hasFIN(segs []*rx) bool {
	for _, s := range segs {
		if s.flags&fFIN != 0 {
			return true
		}
	}
	return false
}

func req(path string) string {
	return "GET " + path + " HTTP/1.1\r\nHost: 10.0.0.22:" + strconv.Itoa(int(port)) + "\r\n\r\n"
}

func body(resp []byte) string {
	i := bytes.Index(resp, []byte("\r\n\r\n"))
	if i < 0 {
		return ""
	}
	return string(resp[i+4:])
}

func testARP() {
	a := make([]byte, 42)
	copy(a[0:], []byte{0xff, 0xff, 0xff, 0xff, 0xff, 0xff})
	copy(a[6:], ourMAC)
	a[12], a[13] = 8, 6
	copy(a[14:], []byte{0, 1, 8, 0, 6, 4, 0, 1})
	copy(a[22:], ourMAC)
	copy(a[28:], ourIP)
	copy(a[38:], guestIP)
	send(a)
	var r []byte
	for t := time.Now(); time.Since(t) < time.Second; {
		r = recvFrame(time.Second)
		if r == nil || (r[12] == 8 && r[13] == 6) {
			break
		}
	}
	ok := r != nil && len(r) >= 42 && r[21] == 2 && bytes.Equal(r[28:32], guestIP) && bytes.Equal(r[32:38], ourMAC) &&
		bytes.Equal(r[38:42], ourIP)
	if ok {
		guestMAC = append([]byte{}, r[22:28]...)
	}
	check("arp/request-for-guest-ip", ok, "no valid ARP reply")
	other := append([]byte{}, a...)
	copy(other[38:], net.IPv4(10, 0, 0, 77).To4())
	send(other)
	f := recvFrame(200 * time.Millisecond)
	check("arp/request-for-other-ip-ignored", f == nil, "guest answered an ARP for another address")
}

// silent sends a malformed SYN and expects no reply.
func silent(name string, s seg) {
	s.sport = newPort()
	s.dport = port
	s.seq = 7
	s.flags = fSYN
	send(frame(s))
	r := recvTCP(s.sport, 250*time.Millisecond)
	check(name, r == nil, fmt.Sprintf("guest replied %+v", r))
}

func testMalformed() {
	silent("ipv4/bad-header-checksum-dropped", seg{badIPSum: true})
	silent("tcp/bad-checksum-dropped", seg{badTCPSum: true})
	silent("ipv4/fragment-dropped", seg{ipMod: func(ip []byte) { binary.BigEndian.PutUint16(ip[6:], 0x2000) }})
	silent("ipv4/version-6-dropped", seg{ipMod: func(ip []byte) { ip[0] = 0x65 }})
	silent("ipv4/ihl-4-dropped", seg{ipMod: func(ip []byte) { ip[0] = 0x44 }})
	silent("ipv4/total-length-overrun-dropped", seg{ipMod: func(ip []byte) { binary.BigEndian.PutUint16(ip[2:], 1400) }})
	silent("ipv4/wrong-destination-dropped", seg{ipMod: func(ip []byte) { ip[19] = 23 }})
	silent("ipv4/protocol-udp-dropped", seg{ipMod: func(ip []byte) { ip[9] = 17 }})
	silent("eth/wrong-destination-mac-dropped", seg{dstMAC: []byte{0x02, 1, 2, 3, 4, 5}})
	silent("tcp/data-offset-too-large-dropped", seg{doff: 15})
	s := seg{sport: newPort(), dport: port, seq: 9, flags: fSYN | fFIN}
	send(frame(s))
	check("tcp/syn-fin-dropped", recvTCP(s.sport, 250*time.Millisecond) == nil, "guest answered SYN+FIN")
}

func testRST() {
	p := newPort()
	send(frame(seg{sport: p, dport: port + 1, seq: 500, flags: fSYN}))
	r := recvTCP(p, time.Second)
	check("tcp/syn-to-closed-port-rst", r != nil && r.flags == fRST|fACK && r.ack == 501 && r.seq == 0 && r.tcpOK,
		fmt.Sprintf("%+v", r))
	p = newPort()
	send(frame(seg{sport: p, dport: port, seq: 600, ack: 0xdeadbeef, flags: fACK}))
	r = recvTCP(p, time.Second)
	check("tcp/ack-without-connection-rst", r != nil && r.flags == fRST && r.seq == 0xdeadbeef && r.tcpOK,
		fmt.Sprintf("%+v", r))
	p = newPort()
	send(frame(seg{sport: p, dport: port, seq: 700, flags: fRST}))
	check("tcp/rst-without-connection-ignored", recvTCP(p, 250*time.Millisecond) == nil, "guest answered a RST")
}

func testHandshakeAndHTTP() {
	p := newPort()
	send(frame(seg{sport: p, dport: port, seq: 41, flags: fSYN, opts: []byte{2, 4, 0x03, 0xe8}}))
	r := recvTCP(p, time.Second)
	ok := r != nil && r.flags == fSYN|fACK && r.ack == 42 && len(r.opts) == 4 && bytes.Equal(r.opts, []byte{2, 4, 5, 0xb4}) &&
		r.ipOK && r.tcpOK
	check("tcp/syn-ack-mss-option-and-checksums", ok, fmt.Sprintf("%+v", r))
	if r != nil {
		send(frame(seg{sport: p, dport: port, seq: 41, flags: fSYN, opts: []byte{2, 4, 0x03, 0xe8}}))
		r2 := recvTCP(p, time.Second)
		check("tcp/retransmitted-syn-gets-same-syn-ack", r2 != nil && r2.flags == fSYN|fACK && r2.seq == r.seq,
			fmt.Sprintf("%+v", r2))
		send(frame(seg{sport: p, dport: port, seq: 42, ack: r.seq, flags: fACK}))
		bad := recvTCP(p, time.Second)
		check("tcp/bad-handshake-ack-rst", bad != nil && bad.flags&fRST != 0, fmt.Sprintf("%+v", bad))
	}

	c := handshake("w8")
	if c == nil {
		return
	}
	resp, segs := c.request(req("/kv/42"), true)
	check("http/kv-body-exact", body(resp) == `{"k":42,"v":"val-42-tier2"}`, string(resp))
	check("http/reply-checksums", allChecksumsOK(segs) && len(segs) > 0, "bad checksum in reply")
	check("http/content-length-header", strings.Contains(string(resp), "content-length: 27\r\n"), string(resp))

	w1 := req("/users/7/posts/item3?fmt=short")
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK, data: []byte(w1[:20])}))
	c.snd += 20
	first, _ := c.collect(true, 200*time.Millisecond)
	check("tcp/partial-request-no-response", len(first) == 0, string(first))
	resp, _ = c.request(w1[20:], true)
	check("tcp/split-request-reassembled", body(resp) == `{"id":7,"slug":"item3","fmt":"short","ok":true}`, string(resp))

	two := req("/kv/1") + req("/kv/2")
	resp, _ = c.request(two, true)
	check("http/pipelined-two-responses", strings.Count(string(resp), "HTTP/1.1 200 OK") == 2 &&
		strings.Contains(string(resp), `"val-1-tier1"`) && strings.Contains(string(resp), `"val-2-tier2"`), string(resp))

	ooo := req("/kv/3")
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd + 1000, ack: c.rcv, flags: fACK, data: []byte(ooo)}))
	r = recvTCP(c.sport, 300*time.Millisecond)
	check("tcp/out-of-order-dup-ack-no-data", r != nil && r.flags == fACK && r.ack == c.snd && len(r.data) == 0,
		fmt.Sprintf("%+v", r))
	resp, _ = c.request(ooo, true)
	check("tcp/in-order-after-ooo-served", strings.Contains(string(resp), `"val-3-tier3"`), string(resp))

	dup := req("/kv/4")
	resp, _ = c.request(dup, true)
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd - uint32(len(dup)), ack: c.rcv, flags: fACK, data: []byte(dup)}))
	again, segs2 := c.collect(true, 300*time.Millisecond)
	check("tcp/duplicate-segment-acked-not-reserved", strings.Contains(string(resp), "val-4") && len(again) == 0 &&
		len(segs2) == 1 && segs2[0].ack == c.snd, fmt.Sprintf("%d segs, %q", len(segs2), again))

	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fSYN}))
	r = recvTCP(c.sport, 300*time.Millisecond)
	check("tcp/syn-in-established-challenge-ack", r != nil && r.flags == fACK && r.ack == c.snd, fmt.Sprintf("%+v", r))
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd + 10, ack: c.rcv, flags: fRST}))
	r = recvTCP(c.sport, 300*time.Millisecond)
	check("tcp/in-window-rst-challenge-ack", r != nil && r.flags == fACK && r.ack == c.snd, fmt.Sprintf("%+v", r))

	head := "HEAD /kv/5 HTTP/1.1\r\nHost: x\r\n\r\n"
	resp, _ = c.request(head, true)
	check("http/head-headers-only", strings.HasPrefix(string(resp), "HTTP/1.1 200 OK") && body(resp) == "" &&
		strings.Contains(string(resp), "content-length: 25\r\n"), string(resp))
	resp, _ = c.request(req("/nope"), true)
	check("http/unknown-route-404", strings.HasPrefix(string(resp), "HTTP/1.1 404 Not Found"), string(resp))
	resp, _ = c.request("POST /kv/1 HTTP/1.1\r\nHost: x\r\n\r\n", true)
	check("http/post-405", strings.HasPrefix(string(resp), "HTTP/1.1 405 Method Not Allowed"), string(resp))

	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fRST}))
	time.Sleep(20 * time.Millisecond)
	send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK}))
	r = recvTCP(c.sport, 300*time.Millisecond)
	check("tcp/exact-rst-closes-connection", r != nil && r.flags == fRST, fmt.Sprintf("%+v", r))
}

func testBadRequests() {
	cases := []struct{ name, req string }{
		{"http/bare-lf-400", "GET /kv/1 HTTP/1.1\nHost: x\n\n\r\n\r\n"},
		{"http/missing-host-400", "GET /kv/1 HTTP/1.1\r\nAccept: */*\r\n\r\n"},
		{"http/duplicate-host-400", "GET /kv/1 HTTP/1.1\r\nHost: a\r\nHost: b\r\n\r\n"},
		{"http/bad-version-400", "GET /kv/1 HTTP/2.0\r\nHost: x\r\n\r\n"},
		{"http/obs-fold-400", "GET /kv/1 HTTP/1.1\r\nHost: x\r\nX-A: 1\r\n  folded\r\n\r\n"},
		{"http/transfer-encoding-400", "GET /kv/1 HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n"},
		{"http/content-length-body-400", "GET /kv/1 HTTP/1.1\r\nHost: x\r\nContent-Length: 5\r\n\r\n"},
		{"http/space-before-colon-400", "GET /kv/1 HTTP/1.1\r\nHost : x\r\n\r\n"},
		{"http/control-char-in-value-400", "GET /kv/1 HTTP/1.1\r\nHost: x\x01y\r\n\r\n"},
		{"http/relative-target-400", "GET kv/1 HTTP/1.1\r\nHost: x\r\n\r\n"},
	}
	for _, tc := range cases {
		c := handshake(tc.name)
		if c == nil {
			continue
		}
		resp, segs := c.request(tc.req, true)
		check(tc.name, strings.HasPrefix(string(resp), "HTTP/1.1 400 Bad Request") && hasFIN(segs), string(resp))
		c.close()
	}
}

func testCloseAndRetransmit() {
	c := handshake("close")
	if c != nil {
		resp, segs := c.request("GET /kv/9 HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n", true)
		check("http/connection-close-response-then-fin", strings.Contains(string(resp), "connection: close\r\n") &&
			hasFIN(segs), string(resp))
	}
	c = handshake("fin")
	if c != nil {
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fFIN | fACK}))
		c.snd++
		_, segs := c.collect(false, 300*time.Millisecond)
		var fin *rx
		for _, s := range segs {
			if s.flags&fFIN != 0 {
				fin = s
			}
		}
		check("tcp/peer-fin-acked-and-fin-sent", fin != nil && fin.ack == c.snd, fmt.Sprintf("%d segs", len(segs)))
		if fin != nil {
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: fin.seq + 1, flags: fACK}))
			time.Sleep(20 * time.Millisecond)
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: fin.seq + 1, flags: fACK}))
			r := recvTCP(c.sport, 300*time.Millisecond)
			check("tcp/last-ack-closes-connection", r != nil && r.flags == fRST, fmt.Sprintf("%+v", r))
		}
	}
	c = handshake("req-fin")
	if c != nil {
		data := req("/kv/12")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH | fFIN, data: []byte(data)}))
		c.snd += uint32(len(data)) + 1
		resp, segs := c.collect(true, 300*time.Millisecond)
		check("tcp/request-with-fin-served-then-fin", strings.Contains(string(resp), `"val-12-tier4"`) && hasFIN(segs),
			string(resp))
	}
	c = handshake("rto")
	if c != nil {
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(req("/kv/11"))}))
		c.snd += uint32(len(req("/kv/11")))
		r1 := recvTCP(c.sport, 300*time.Millisecond)
		t0 := time.Now()
		r2 := recvTCP(c.sport, 2*time.Second)
		dt := time.Since(t0)
		check("tcp/rto-retransmits-unacked-response", r1 != nil && r2 != nil && r2.seq == r1.seq &&
			bytes.Equal(r1.data, r2.data) && len(r1.data) > 0 && dt > 100*time.Millisecond,
			fmt.Sprintf("r1=%v r2=%v dt=%v", r1 != nil, r2 != nil, dt))
		c.close()
	}
}

// testHardening covers RFC 5961 acceptability, persist, error-response framing, pipelining under
// backpressure with a FIN, absolute-form targets, leading empty lines and canonical IDs.
func testHardening() {
	c := handshake("oow-ack")
	if c != nil {
		data := req("/kv/13")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(data)}))
		c.snd += uint32(len(data))
		r1 := recvTCP(c.sport, 300*time.Millisecond)
		if r1 != nil {
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd + 50000, ack: r1.seq + uint32(len(r1.data)), flags: fACK}))
		}
		// The out-of-window segment must not acknowledge r1: the guest answers with an immediate pure ACK and
		// later retransmits r1 because it is still outstanding.
		var ack, retx *rx
		for t0 := time.Now(); time.Since(t0) < 2*time.Second && retx == nil; {
			r := recvTCP(c.sport, time.Second)
			if r == nil || r1 == nil {
				continue
			}
			if ack == nil && retx == nil && r.flags == fACK && len(r.data) == 0 &&
				r.ack == c.snd && r.seq == r1.seq+uint32(len(r1.data)) {
				ack = r
			}
			if r.seq == r1.seq && len(r.data) > 0 {
				retx = r
			}
		}
		check("tcp/out-of-window-ack-ignored", r1 != nil && ack != nil && retx != nil && bytes.Equal(retx.data, r1.data),
			fmt.Sprintf("r1=%v ack=%v retx=%v", r1 != nil, ack != nil, retx != nil))
		c.close()
	}
	c = handshake("persist")
	if c != nil {
		data := req("/kv/14")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(data), zeroWin: true}))
		c.snd += uint32(len(data))
		var probe *rx
		var early []byte
		for t0 := time.Now(); time.Since(t0) < 3*time.Second && probe == nil; {
			r := recvTCP(c.sport, time.Second)
			if r == nil {
				continue
			}
			if len(r.data) > 0 {
				early = r.data
			}
			if r.seq == c.rcv-1 && len(r.data) == 0 {
				probe = r
			}
		}
		check("tcp/zero-window-holds-data-and-probes", probe != nil && early == nil, fmt.Sprintf("probe=%v data=%q", probe != nil, early))
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK}))
		resp, _ := c.collect(true, 500*time.Millisecond)
		check("tcp/window-reopen-resumes-data", strings.Contains(string(resp), `"val-14-tier6"`), string(resp))
		c.close()
	}
	c = handshake("fin-zero-window")
	if c != nil {
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fFIN | fACK, zeroWin: true}))
		c.snd++
		var gotFin, gotProbe bool
		for t0 := time.Now(); time.Since(t0) < 2500*time.Millisecond && !gotProbe; {
			r := recvTCP(c.sport, time.Second)
			if r == nil {
				continue
			}
			gotFin = gotFin || r.flags&fFIN != 0
			gotProbe = gotProbe || (r.seq == c.rcv-1 && len(r.data) == 0 && r.flags&fFIN == 0)
		}
		check("tcp/pending-fin-held-by-zero-window-probes", gotProbe && !gotFin,
			fmt.Sprintf("probe=%v fin=%v", gotProbe, gotFin))
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK}))
		_, segs := c.collect(true, 500*time.Millisecond)
		check("tcp/window-reopen-releases-fin", hasFIN(segs), fmt.Sprintf("%d segs", len(segs)))
	}
	c = handshake("zero-window-silent")
	if c != nil {
		data := req("/kv/15")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(data), zeroWin: true}))
		var rst *rx
		for t0 := time.Now(); time.Since(t0) < 8*time.Second && rst == nil; {
			if r := recvTCP(c.sport, time.Second); r != nil && r.flags&fRST != 0 {
				rst = r
			}
		}
		check("tcp/silent-zero-window-peer-reclaimed", rst != nil, "no RST after the idle period")
	}
	c = handshake("idle-close")
	if c != nil {
		// With the idle period shortened to 3 s, a silent keep-alive connection gets a FIN, then (unacknowledged)
		// a FIN retransmission after the RTO, not an immediate reset.
		var fin1, next *rx
		for t0 := time.Now(); time.Since(t0) < 6*time.Second && next == nil; {
			r := recvTCP(c.sport, time.Second)
			if r == nil {
				continue
			}
			if fin1 == nil {
				if r.flags&fFIN != 0 {
					fin1 = r
				}
			} else {
				next = r
			}
		}
		check("tcp/idle-close-fin-retransmitted-not-reset", fin1 != nil && next != nil && next.flags&fFIN != 0 &&
			next.flags&fRST == 0 && next.seq == fin1.seq, fmt.Sprintf("fin=%v next=%+v", fin1 != nil, next))
		c.close()
	}
	c = handshake("time-wait")
	if c != nil {
		resp, segs := c.request("GET /kv/16 HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n", true)
		if hasFIN(segs) && len(resp) > 0 {
			fin := frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fFIN | fACK})
			send(fin)
			_ = recvTCP(c.sport, 200*time.Millisecond)
			time.Sleep(500 * time.Millisecond)
			send(fin)
			r := recvTCP(c.sport, 200*time.Millisecond)
			check("tcp/time-wait-reacks-retransmitted-fin", r != nil && r.flags == fACK && r.ack == c.snd+1,
				fmt.Sprintf("%+v", r))
			time.Sleep(650 * time.Millisecond)
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd + 1, ack: c.rcv, flags: fACK}))
			r = recvTCP(c.sport, 200*time.Millisecond)
			check("tcp/time-wait-timer-restarted-by-fin", r == nil, fmt.Sprintf("%+v", r))
			time.Sleep(900 * time.Millisecond)
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd + 1, ack: c.rcv, flags: fACK}))
			r = recvTCP(c.sport, 300*time.Millisecond)
			check("tcp/time-wait-expires", r != nil && r.flags&fRST != 0, fmt.Sprintf("%+v", r))
		} else {
			check("tcp/time-wait-setup", false, string(resp))
		}
	}
	c = handshake("head404")
	if c != nil {
		resp, _ := c.request("HEAD /nope HTTP/1.1\r\nHost: x\r\n\r\n", true)
		check("http/head-404-has-no-body", strings.HasPrefix(string(resp), "HTTP/1.1 404") && body(resp) == "" &&
			strings.Contains(string(resp), "content-length: 9\r\n"), string(resp))
		resp, segs := c.request("POST /kv/1 HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n", true)
		check("http/405-honors-connection-close", strings.HasPrefix(string(resp), "HTTP/1.1 405") &&
			strings.Contains(string(resp), "connection: close\r\n") && hasFIN(segs), string(resp))
	}
	c = handshake("pipe-fin")
	if c != nil {
		data := req("/table/1") + req("/table/2")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH | fFIN, data: []byte(data)}))
		c.snd += uint32(len(data)) + 1
		resp, segs := c.collect(true, 800*time.Millisecond)
		check("http/pipelined-backpressure-then-fin", strings.Count(string(resp), "HTTP/1.1 200 OK") == 2 &&
			strings.Contains(string(resp), "<title>Page 2</title>") && hasFIN(segs), fmt.Sprintf("%d bytes", len(resp)))
	}
	c = handshake("abs-form")
	if c != nil {
		resp, _ := c.request("\r\n\r\nGET http://10.0.0.22/kv/007 HTTP/1.1\r\nHost: 10.0.0.22\r\n\r\n", true)
		check("http/leading-crlfs-absolute-form-canonical-id", body(resp) == `{"k":7,"v":"val-7-tier7"}`, string(resp))
		resp, _ = c.request("GET http://evil.example?x=/kv/2 HTTP/1.1\r\nHost: x\r\n\r\n", true)
		check("http/absolute-form-query-is-not-a-path", strings.HasPrefix(string(resp), "HTTP/1.1 404"), string(resp))
		c.close()
	}
	for _, tc := range []struct{ name, req string }{
		{"http/malformed-host-bracket-400", "GET /kv/1 HTTP/1.1\r\nHost: [bad\r\n\r\n"},
		{"http/malformed-host-port-400", "GET /kv/1 HTTP/1.1\r\nHost: x:nope\r\n\r\n"},
		{"http/empty-authority-400", "GET http:///kv/1 HTTP/1.1\r\nHost: x\r\n\r\n"},
		{"http/empty-host-with-port-400", "GET http://:80/kv/1 HTTP/1.1\r\nHost: x\r\n\r\n"},
		{"http/bad-ip-literal-400", "GET /kv/1 HTTP/1.1\r\nHost: [.]\r\n\r\n"},
		{"http/ipv6-too-few-groups-400", "GET /kv/1 HTTP/1.1\r\nHost: [1:2:3]\r\n\r\n"},
		{"http/ipv6-too-many-groups-400", "GET /kv/1 HTTP/1.1\r\nHost: [1:2:3:4:5:6:7:8:9]\r\n\r\n"},
		{"http/ipv6-bad-dotted-tail-400", "GET http://[::ffff:999.1.1.1]/kv/1 HTTP/1.1\r\nHost: x\r\n\r\n"},
	} {
		if c = handshake(tc.name); c != nil {
			resp, _ := c.request(tc.req, true)
			check(tc.name, strings.HasPrefix(string(resp), "HTTP/1.1 400"), string(resp))
			c.close()
		}
	}
	if c = handshake("ip-literals"); c != nil {
		resp, _ := c.request("GET http://[v1.fe]/kv/1 HTTP/1.1\r\nHost: [1:2:3:4:5:6:7:8]:18080\r\n\r\n", true)
		check("http/ipvfuture-and-ipv6-literals-accepted", strings.HasPrefix(string(resp), "HTTP/1.1 200"), string(resp))
		c.close()
	}
	if c = handshake("shrink"); c != nil {
		// The peer shrinks its window to zero while a response is outstanding: the guest must probe (RFC 9293
		// 3.8.6.1) rather than time the connection out, then retransmit once the window reopens.
		d1 := req("/kv/19")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(d1)}))
		c.snd += uint32(len(d1))
		r1 := recvTCP(c.sport, 300*time.Millisecond)
		var probe, rst *rx
		if r1 != nil {
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK, zeroWin: true}))
			for t0 := time.Now(); time.Since(t0) < 2500*time.Millisecond && probe == nil && rst == nil; {
				r := recvTCP(c.sport, time.Second)
				if r == nil {
					continue
				}
				if r.flags&fRST != 0 {
					rst = r
				} else if r.seq == r1.seq-1 && len(r.data) == 0 {
					probe = r
				}
			}
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK}))
		}
		r2 := recvTCP(c.sport, time.Second)
		check("tcp/window-shrunk-to-zero-probes-then-resumes", r1 != nil && probe != nil && rst == nil && r2 != nil &&
			r2.seq == r1.seq && bytes.Equal(r2.data, r1.data), fmt.Sprintf("probe=%v rst=%v r2=%v", probe != nil, rst != nil, r2 != nil))
		c.close()
	}
	if c = handshake("karn"); c != nil {
		// After a timeout, the backed-off RTO is kept for the next flight until a fresh RTT sample exists.
		d1 := req("/kv/17")
		send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(d1)}))
		c.snd += uint32(len(d1))
		r1 := recvTCP(c.sport, 300*time.Millisecond)
		r2 := recvTCP(c.sport, time.Second)
		ok := r1 != nil && r2 != nil && r2.seq == r1.seq
		if ok {
			c.rcv = r1.seq + uint32(len(r1.data))
			d2 := req("/kv/18")
			send(frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(d2)}))
			c.snd += uint32(len(d2))
			r3 := recvTCP(c.sport, 300*time.Millisecond)
			t0 := time.Now()
			r4 := recvTCP(c.sport, 2*time.Second)
			dt := time.Since(t0)
			ok = r3 != nil && r4 != nil && r4.seq == r3.seq && dt > 300*time.Millisecond
			check("tcp/karn-backoff-kept-for-next-flight", ok, fmt.Sprintf("dt=%v", dt))
		} else {
			check("tcp/karn-backoff-kept-for-next-flight", false, "no first retransmission")
		}
		c.close()
	}
	if c = handshake("head-400"); c != nil {
		resp, _ := c.request("HEAD /kv/1 HTTP/1.1\r\nAccept: x\r\n\r\n", true)
		check("http/head-400-has-no-body", strings.HasPrefix(string(resp), "HTTP/1.1 400") && body(resp) == "", string(resp))
		c.close()
	}
}

// w4Escape is the bench/web HTML escaping (& < > " ').
func w4Escape(s string) string {
	var b strings.Builder
	for i := 0; i < len(s); i++ {
		switch s[i] {
		case '&':
			b.WriteString("&amp;")
		case '<':
			b.WriteString("&lt;")
		case '>':
			b.WriteString("&gt;")
		case '"':
			b.WriteString("&quot;")
		case '\'':
			b.WriteString("&#x27;")
		default:
			b.WriteByte(s[i])
		}
	}
	return b.String()
}

// w4URL is the bench/web href check: http(s)/mailto or a relative "/", "#", "?" form without control bytes,
// DEL or backslashes, and never "//".
func w4URL(u string) string {
	if len(u) == 0 {
		return "#blocked-url"
	}
	for i := 0; i < len(u); i++ {
		if u[i] <= 31 || u[i] == 127 || u[i] == '\\' {
			return "#blocked-url"
		}
	}
	if len(u) >= 2 && u[0] == '/' && u[1] == '/' {
		return "#blocked-url"
	}
	lu := strings.ToLower(u)
	if strings.HasPrefix(lu, "http://") || strings.HasPrefix(lu, "https://") || strings.HasPrefix(lu, "mailto:") ||
		u[0] == '/' || u[0] == '#' || u[0] == '?' {
		return u
	}
	return "#blocked-url"
}

// w4Body renders the bench/web W4 page `pg` (reference for the byte-exact check).
func w4Body(pg int) string {
	var b strings.Builder
	fmt.Fprintf(&b, "<!doctype html><html><head><title>Page %d</title></head><body><table><tbody>", pg)
	for i := 0; i < 100; i++ {
		uid := pg*100 + i
		u := fmt.Sprintf("https://example.com/u/%d", uid)
		if i&7 == 0 {
			u = "java\tscript:alert(1)"
		}
		fmt.Fprintf(&b, "<tr><td>%d</td><td>%s</td><td><a href=\"%s\">profile</a></td></tr>", uid,
			w4Escape(fmt.Sprintf("User <%d> & \"quote\" 'x'", uid)), w4Escape(w4URL(u)))
	}
	b.WriteString("</tbody></table></body></html>")
	return b.String()
}

// testRxPartialChecksum injects requests whose virtio_net_hdr says NEEDS_CSUM with the TCP checksum field holding
// only the pseudo-header sum (as a local Linux sender's frames do). With the TAP offload on they reach the guest
// as NEEDS_CSUM frames; without it the kernel completes the checksum at the given start and offset first. Either
// way the guest must serve a request whose metadata and seed are right, and drop without any TCP segment in reply
// one whose seed is wrong, whose csum_start is not the TCP header, whose csum_offset is not the TCP checksum (the
// urgent pointer instead), or that carries nonzero trailing bytes after the IPv4 packet (which the partial checksum
// would cover); zero padding up to the 60-byte Ethernet minimum is accepted.
func testRxPartialChecksum() {
	c := handshake("rx-partial")
	if c == nil {
		return
	}
	partialFrame := func(data string, seedXor uint16) []byte {
		f := frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fACK | fPSH, data: []byte(data)})
		tl := len(f) - 34
		binary.BigEndian.PutUint16(f[50:], ^csum(nil, pseudo(ourIP, guestIP, tl))^seedXor)
		return f
	}
	r1 := req("/kv/21")
	for _, bad := range []struct {
		name          string
		seedXor       uint16
		start, offset uint16
		trailer       []byte
	}{{"bad-seed", 0x0101, 34, 16, nil}, {"bad-start", 0, 36, 14, nil}, {"bad-offset", 0, 34, 18, nil},
		{"trailer", 0, 34, 16, []byte{0x5a, 0xa5, 0x11, 0x22}}} {
		sendVH(append(partialFrame(r1, bad.seedXor), bad.trailer...), vnetNeedsCsum, bad.start, bad.offset)
		r := recvTCP(c.sport, 250*time.Millisecond)
		check("rx/partial-checksum-"+bad.name+"-dropped", r == nil, fmt.Sprintf("guest replied %+v", r))
	}
	sendVH(partialFrame(r1, 0), vnetNeedsCsum, 34, 16)
	c.snd += uint32(len(r1))
	got, _ := c.collect(true, 300*time.Millisecond)
	check("rx/partial-checksum-valid-served", body(got) == `{"k":21,"v":"val-21-tier5"}`, string(got))
	// A 54-byte FIN zero-padded to the 60-byte Ethernet minimum, with a valid seed, must be accepted (its ACK).
	fin := frame(seg{sport: c.sport, dport: port, seq: c.snd, ack: c.rcv, flags: fFIN | fACK})
	binary.BigEndian.PutUint16(fin[50:], ^csum(nil, pseudo(ourIP, guestIP, len(fin)-34)))
	sendVH(append(fin, make([]byte, 60-len(fin))...), vnetNeedsCsum, 34, 16)
	var finAck *rx
	for r := recvTCP(c.sport, 300*time.Millisecond); r != nil; r = recvTCP(c.sport, 100*time.Millisecond) {
		if r.ack == c.snd+1 {
			finAck = r
		}
	}
	check("rx/partial-checksum-zero-padded-fin-accepted", finAck != nil, "no ACK of the padded FIN")
	c.close()
}

// testW4Offload fetches W4 pages (rendered straight into the response stream behind a fixed-length header) and
// checks the body byte for byte, the 6-byte padded content-length value, and the offload contract of every
// segment: offload=1 needs at least one TSO segment (TCPv4 GSO with gso_size equal to the MSS the probe offered,
// longer than one frame, at most 16 KiB of payload), every other segment without GSO, and every segment's
// checksum left for the device (csum_start 34, csum_offset 16, exact pseudo-header sum); offload=0 needs complete
// checksums, no GSO and frames of at most 1514 bytes.
func testW4Offload() {
	// Page 7 (14,075 bytes with headers) fits a fresh connection's 10-MSS initial window at MSS 1460, so with
	// offloads it must arrive as exactly one data segment; page 99999 (15,227 bytes) at MSS 1000 exceeds the
	// 10,000-byte initial window and must arrive as exactly two (10,000 bytes, then the rest after the ACK).
	for _, tc := range []struct {
		pg   int
		mss  uint16
		nTSO int
	}{{7, 1460, 1}, {99999, 1000, 2}} {
		pg := tc.pg
		c := handshakeMSS("w4", tc.mss)
		if c == nil {
			return
		}
		resp, segs := c.request(req("/table/"+strconv.Itoa(pg)), true)
		want := w4Body(pg)
		got := body(resp)
		check(fmt.Sprintf("w4/page-%d-body-byte-exact", pg), got == want, fmt.Sprintf("got %d bytes, want %d", len(got), len(want)))
		hdr := string(resp)
		if i := strings.Index(hdr, "\r\n\r\n"); i >= 0 {
			hdr = hdr[:i+2]
		}
		cl, raw := -1, ""
		for _, line := range strings.Split(hdr, "\r\n") {
			if k, v, ok := strings.Cut(line, ":"); ok && strings.EqualFold(k, "content-length") {
				raw = v
				cl, _ = strconv.Atoi(strings.Trim(v, " \t"))
			}
		}
		check(fmt.Sprintf("w4/page-%d-content-length", pg), cl == len(want) && len(raw) == 6,
			fmt.Sprintf("content-length %q, body %d", raw, len(want)))
		// Shape counts use first transmissions only (a late ACK may legitimately cause an RTO retransmission);
		// checksums and offload metadata are checked on every segment.
		tso, partial, big, maxPay, badGSO, dataSegs := 0, 0, 0, 0, 0, 0
		seen := map[uint32]bool{}
		for _, r := range segs {
			first := len(r.data) > 0 && !seen[r.seq]
			if first {
				seen[r.seq] = true
				dataSegs++
			}
			if r.partial {
				partial++
			}
			if r.frameLen > 1514 {
				big++
			}
			// A TSO segment is a TCPv4 GSO segment longer than the offered MSS with gso_size equal to it; every
			// other segment carries no GSO and at most one MSS.
			if r.vh.gsoType == vnetGsoTCPv4 {
				if first {
					tso++
				}
				if r.vh.gsoSize != tc.mss || len(r.data) <= int(tc.mss) {
					badGSO++
				}
			} else if r.vh.gsoType != vnetGsoNone || len(r.data) > int(tc.mss) {
				badGSO++
			}
			if len(r.data) > maxPay {
				maxPay = len(r.data)
			}
		}
		if offload {
			check(fmt.Sprintf("w4/page-%d-tso-segments", pg), tso == tc.nTSO && dataSegs == tc.nTSO && badGSO == 0 && maxPay <= 16384,
				fmt.Sprintf("%d TSO of %d data segments (want %d), %d bad GSO headers or sizes, max payload %d", tso, dataSegs, tc.nTSO, badGSO, maxPay))
			check(fmt.Sprintf("w4/page-%d-device-checksums", pg), allChecksumsOK(segs) && partial == len(segs) && len(segs) > 0,
				fmt.Sprintf("%d of %d segments offloaded", partial, len(segs)))
		} else {
			check(fmt.Sprintf("w4/page-%d-mss-frames-only", pg), big == 0 && tso == 0 && badGSO == 0 && maxPay <= int(tc.mss),
				fmt.Sprintf("%d large frames, %d GSO segments, %d bad, max payload %d", big, tso, badGSO, maxPay))
			check(fmt.Sprintf("w4/page-%d-software-checksums", pg), allChecksumsOK(segs) && partial == 0 && len(segs) > 0,
				fmt.Sprintf("%d of %d segments offloaded", partial, len(segs)))
		}
		c.close()
	}
}

func main() {
	if len(os.Args) != 4 && len(os.Args) != 5 {
		fmt.Fprintf(os.Stderr, "Usage: uk_wire_probe <ifname> <guest-ip> <guest-port> [offload=0|1]\n")
		os.Exit(2)
	}
	if len(os.Args) == 5 {
		switch os.Args[4] {
		case "offload=1":
		case "offload=0":
			offload = false
		default:
			fmt.Fprintf(os.Stderr, "bad offload argument\n")
			os.Exit(2)
		}
	}
	ifi, err := net.InterfaceByName(os.Args[1])
	if err != nil {
		fmt.Fprintf(os.Stderr, "interface: %v\n", err)
		os.Exit(1)
	}
	ifIndex = ifi.Index
	guestIP = net.ParseIP(os.Args[2]).To4()
	p, err := strconv.Atoi(os.Args[3])
	if err != nil || p <= 0 || p > 65535 || guestIP == nil {
		fmt.Fprintf(os.Stderr, "bad guest address or port\n")
		os.Exit(2)
	}
	port = uint16(p)
	fd, err = syscall.Socket(syscall.AF_PACKET, syscall.SOCK_RAW, int(htons(syscall.ETH_P_ALL)))
	if err != nil {
		fmt.Fprintf(os.Stderr, "AF_PACKET socket (needs CAP_NET_RAW in the namespace): %v\n", err)
		os.Exit(1)
	}
	if err := syscall.Bind(fd, &syscall.SockaddrLinklayer{Protocol: htons(syscall.ETH_P_ALL), Ifindex: ifIndex}); err != nil {
		fmt.Fprintf(os.Stderr, "bind: %v\n", err)
		os.Exit(1)
	}
	if err := syscall.SetsockoptInt(fd, syscall.SOL_PACKET, packetVnetHdr, 1); err != nil {
		fmt.Fprintf(os.Stderr, "PACKET_VNET_HDR: %v\n", err)
		os.Exit(1)
	}
	drain(100 * time.Millisecond)
	testARP()
	if guestMAC == nil {
		fmt.Printf("WIRE-PROBE pass=%d fail=%d\n", pass, fail+1)
		os.Exit(1)
	}
	testMalformed()
	testRST()
	testHandshakeAndHTTP()
	testBadRequests()
	testCloseAndRetransmit()
	testHardening()
	testRxPartialChecksum()
	testW4Offload()
	fmt.Printf("WIRE-PROBE pass=%d fail=%d\n", pass, fail)
	if fail > 0 {
		os.Exit(1)
	}
}
