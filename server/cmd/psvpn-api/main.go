package main

import (
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"strings"

	"github.com/NoahWhiteson/PSVPN/server/internal/buildinfo"
	"github.com/NoahWhiteson/PSVPN/server/internal/config"
	"github.com/NoahWhiteson/PSVPN/server/internal/store"
	"github.com/NoahWhiteson/PSVPN/server/internal/wireguard"
)

type enrollRequest struct {
	PublicKey  string `json:"public_key"`
	DeviceName string `json:"device_name"`
}

type enrollResponse struct {
	ClientAddress   string   `json:"client_address"`
	ServerPublicKey string   `json:"server_public_key"`
	Endpoint        string   `json:"endpoint"`
	DNS             []string `json:"dns"`
	AllowedIPs      string   `json:"allowed_ips"`
}

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatal(err)
	}

	st, err := store.Open(cfg.PeersDBPath, cfg.ServerIP, cfg.Subnet)
	if err != nil {
		log.Fatal(err)
	}
	wg := wireguard.New(cfg.WGInterface, cfg.WGConfigPath)

	logSetupPayload(cfg)

	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok"))
	})

	mux.HandleFunc("POST /v1/enroll", func(w http.ResponseWriter, r *http.Request) {
		if os.Getenv("PSVPN_WG_DISABLED") == "1" {
			http.Error(w, "wireguard not running: enable privileged mode in Coolify (see server/COOLIFY.md)", http.StatusServiceUnavailable)
			return
		}
		if !authorize(r, cfg.EnrollToken) {
			http.Error(w, "unauthorized", http.StatusUnauthorized)
			return
		}

		var req enrollRequest
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			http.Error(w, "invalid json", http.StatusBadRequest)
			return
		}
		req.PublicKey = strings.TrimSpace(req.PublicKey)
		if req.PublicKey == "" {
			http.Error(w, "public_key required", http.StatusBadRequest)
			return
		}

		peer, err := st.Enroll(req.PublicKey, strings.TrimSpace(req.DeviceName))
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}

		if err := wg.UpsertPeer(peer.PublicKey, peer.ClientIP); err != nil {
			http.Error(w, "wireguard: "+err.Error(), http.StatusInternalServerError)
			return
		}

		serverPub, err := wg.ServerPublicKey()
		if err != nil {
			http.Error(w, "wireguard: "+err.Error(), http.StatusInternalServerError)
			return
		}

		resp := enrollResponse{
			ClientAddress:   peer.ClientIP + "/32",
			ServerPublicKey: serverPub,
			Endpoint:        normalizeWgEndpoint(cfg.Endpoint),
			DNS:             cfg.DNS,
			AllowedIPs:      cfg.AllowedIPs,
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(resp)
	})

	addr := cfg.ListenAddr
	log.Printf("psvpn-api listening on %s (commit %s)", addr, buildinfo.Commit)
	log.Fatal(http.ListenAndServe(addr, logRequest(mux)))
}

func normalizeWgEndpoint(s string) string {
	s = strings.TrimSpace(s)
	lower := strings.ToLower(s)
	for _, p := range []string{"udp://", "tcp://", "http://", "https://"} {
		if strings.HasPrefix(lower, p) {
			s = strings.TrimSpace(s[len(p):])
			lower = strings.ToLower(s)
		}
	}
	return strings.Trim(s, "/")
}

func logSetupPayload(cfg config.Config) {
	api := strings.TrimSpace(os.Getenv("PSVPN_PUBLIC_API_URL"))
	if api == "" {
		host := cfg.Endpoint
		if i := strings.Index(host, ":"); i > 0 {
			host = host[:i]
		}
		api = "http://" + host + ":8443"
	}
	payload := fmt.Sprintf(`{"v":1,"api":"%s","token":"%s"}`, api, cfg.EnrollToken)
	log.Printf("PSVPN setup JSON (PSVPN app Scan setup QR): %s", payload)
}

func authorize(r *http.Request, token string) bool {
	h := r.Header.Get("Authorization")
	if strings.HasPrefix(h, "Bearer ") {
		return strings.TrimPrefix(h, "Bearer ") == token
	}
	return r.Header.Get("X-PSVPN-Token") == token
}

func logRequest(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		log.Printf("%s %s %s", r.RemoteAddr, r.Method, r.URL.Path)
		next.ServeHTTP(w, r)
	})
}