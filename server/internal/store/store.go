package store

import (
	"encoding/json"
	"errors"
	"net"
	"os"
	"path/filepath"
	"sync"
)

var ErrNoCapacity = errors.New("no free client IPs in subnet")

type Peer struct {
	PublicKey  string `json:"public_key"`
	DeviceName string `json:"device_name,omitempty"`
	ClientIP   string `json:"client_ip"`
}

type Store struct {
	mu       sync.Mutex
	path     string
	serverIP string
	subnet   *net.IPNet
	nextHost int
	peers    map[string]Peer
	byPubkey map[string]Peer
}

func Open(path, serverIP, subnetCIDR string) (*Store, error) {
	_, subnet, err := net.ParseCIDR(subnetCIDR)
	if err != nil {
		return nil, err
	}

	s := &Store{
		path:     path,
		serverIP: serverIP,
		subnet:   subnet,
		nextHost: 2,
		peers:    map[string]Peer{},
		byPubkey: map[string]Peer{},
	}

	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return nil, err
	}
	if err := s.load(); err != nil && !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	return s, nil
}

func (s *Store) load() error {
	data, err := os.ReadFile(s.path)
	if err != nil {
		return err
	}
	var peers []Peer
	if err := json.Unmarshal(data, &peers); err != nil {
		return err
	}
	maxHost := 1
	for _, p := range peers {
		s.peers[p.ClientIP] = p
		s.byPubkey[p.PublicKey] = p
		if host := ipHost(p.ClientIP); host >= maxHost {
			maxHost = host + 1
		}
	}
	s.nextHost = maxHost
	if s.nextHost < 2 {
		s.nextHost = 2
	}
	return nil
}

func (s *Store) save() error {
	list := make([]Peer, 0, len(s.peers))
	for _, p := range s.peers {
		list = append(list, p)
	}
	data, err := json.MarshalIndent(list, "", "  ")
	if err != nil {
		return err
	}
	tmp := s.path + ".tmp"
	if err := os.WriteFile(tmp, data, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, s.path)
}

func (s *Store) GetByPublicKey(pubkey string) (Peer, bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	p, ok := s.byPubkey[pubkey]
	return p, ok
}

func (s *Store) Enroll(publicKey, deviceName string) (Peer, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	if p, ok := s.byPubkey[publicKey]; ok {
		return p, nil
	}

	ip, err := s.allocateIP()
	if err != nil {
		return Peer{}, err
	}

	p := Peer{
		PublicKey:  publicKey,
		DeviceName: deviceName,
		ClientIP:   ip,
	}
	s.peers[ip] = p
	s.byPubkey[publicKey] = p
	if err := s.save(); err != nil {
		delete(s.peers, ip)
		delete(s.byPubkey, publicKey)
		return Peer{}, err
	}
	return p, nil
}

func (s *Store) allocateIP() (string, error) {
	for host := s.nextHost; host < 254; host++ {
		ip := incIP(s.subnet.IP, host)
		if !s.subnet.Contains(ip) {
			continue
		}
		candidate := ip.String()
		if candidate == s.serverIP {
			continue
		}
		if _, used := s.peers[candidate]; used {
			continue
		}
		s.nextHost = host + 1
		return candidate, nil
	}
	return "", ErrNoCapacity
}

func incIP(base net.IP, host int) net.IP {
	ip := make(net.IP, len(base))
	copy(ip, base)
	if len(ip) == 16 {
		// IPv4 mapped — work on last 4 bytes
		ip = ip[12:16]
	}
	v := uint32(ip[0])<<24 | uint32(ip[1])<<16 | uint32(ip[2])<<8 | uint32(ip[3])
	v += uint32(host)
	out := make(net.IP, 4)
	out[0] = byte(v >> 24)
	out[1] = byte(v >> 16)
	out[2] = byte(v >> 8)
	out[3] = byte(v)
	return out
}

func ipHost(clientIP string) int {
	ip := net.ParseIP(clientIP)
	if ip == nil {
		return 0
	}
	ip = ip.To4()
	if ip == nil {
		return 0
	}
	base := net.IPv4(10, 66, 66, 0).To4()
	v := uint32(ip[0])<<24 | uint32(ip[1])<<16 | uint32(ip[2])<<8 | uint32(ip[3])
	b := uint32(base[0])<<24 | uint32(base[1])<<16 | uint32(base[2])<<8 | uint32(base[3])
	if v < b {
		return 0
	}
	return int(v - b)
}