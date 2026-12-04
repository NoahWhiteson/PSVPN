package wireguard

import (
	"bufio"
	"fmt"
	"os"
	"os/exec"
	"strings"
)

type Manager struct {
	iface      string
	configPath string
}

func New(iface, configPath string) *Manager {
	return &Manager{iface: iface, configPath: configPath}
}

func (m *Manager) ServerPublicKey() (string, error) {
	out, err := exec.Command("wg", "show", m.iface, "public-key").Output()
	if err != nil {
		return "", fmt.Errorf("wg show public-key: %w", err)
	}
	return strings.TrimSpace(string(out)), nil
}

func (m *Manager) UpsertPeer(publicKey, clientIP string) error {
	allowed := clientIP + "/32"
	cmd := exec.Command("wg", "set", m.iface,
		"peer", publicKey,
		"allowed-ips", allowed,
	)
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("wg set: %w: %s", err, strings.TrimSpace(string(out)))
	}
	return m.appendPeerToConfig(publicKey, allowed)
}

func (m *Manager) appendPeerToConfig(publicKey, allowedIPs string) error {
	marker := "# psvpn:peer:" + publicKey
	data, err := os.ReadFile(m.configPath)
	if err != nil {
		return err
	}
	content := string(data)
	if strings.Contains(content, marker) {
		return nil
	}

	block := fmt.Sprintf("\n%s\n[Peer]\nPublicKey = %s\nAllowedIPs = %s\n", marker, publicKey, allowedIPs)
	f, err := os.OpenFile(m.configPath, os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	defer f.Close()
	_, err = f.WriteString(block)
	return err
}

func ReadPrivateKeyFromConfig(path string) (string, error) {
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()

	sc := bufio.NewScanner(f)
	inInterface := false
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if line == "[Interface]" {
			inInterface = true
			continue
		}
		if strings.HasPrefix(line, "[") {
			inInterface = false
		}
		if inInterface && strings.HasPrefix(line, "PrivateKey") {
			parts := strings.SplitN(line, "=", 2)
			if len(parts) == 2 {
				return strings.TrimSpace(parts[1]), nil
			}
		}
	}
	return "", fmt.Errorf("PrivateKey not found in %s", path)
}