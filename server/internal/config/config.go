package config

import (
	"fmt"
	"os"
	"strings"
)

type Config struct {
	ListenAddr     string
	EnrollToken    string
	Endpoint       string
	WGInterface    string
	WGConfigPath   string
	PeersDBPath    string
	Subnet         string
	ServerIP       string
	DNS            []string
	AllowedIPs     string
}

func Load() (Config, error) {
	cfg := Config{
		ListenAddr:   env("PSVPN_LISTEN", ":8443"),
		EnrollToken:  os.Getenv("PSVPN_ENROLL_TOKEN"),
		Endpoint:     os.Getenv("PSVPN_ENDPOINT"),
		WGInterface:  env("PSVPN_WG_INTERFACE", "wg0"),
		WGConfigPath: env("PSVPN_WG_CONFIG", "/etc/wireguard/wg0.conf"),
		PeersDBPath:  env("PSVPN_PEERS_DB", "/var/lib/psvpn/peers.json"),
		Subnet:       env("PSVPN_SUBNET", "10.66.66.0/24"),
		ServerIP:     env("PSVPN_SERVER_IP", "10.66.66.1"),
		AllowedIPs:   env("PSVPN_ALLOWED_IPS", "0.0.0.0/0,::/0"),
	}

	dns := env("PSVPN_DNS", "1.1.1.1,1.0.0.1")
	cfg.DNS = splitComma(dns)

	if cfg.EnrollToken == "" {
		return cfg, fmt.Errorf("PSVPN_ENROLL_TOKEN is required")
	}
	if cfg.Endpoint == "" {
		return cfg, fmt.Errorf("PSVPN_ENDPOINT is required (public IP or hostname:51820)")
	}
	return cfg, nil
}

func env(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func splitComma(s string) []string {
	var out []string
	for _, p := range strings.Split(s, ",") {
		p = strings.TrimSpace(p)
		if p != "" {
			out = append(out, p)
		}
	}
	return out
}