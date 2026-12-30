// The public stream listener selects this loopback service only for verified
// external names. Recheck the allowlist for every handshake and HTTP request.
package main

import (
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"net/http/httputil"
	"net/netip"
	"net/url"
	"os"
	"strings"
	"sync/atomic"
	"time"

	"golang.org/x/crypto/acme/autocert"
	"golang.org/x/net/publicsuffix"
)

type route struct {
	Type, VMIP, Hostname string
	Port                 int
	Domains              []string
}
type snapshot struct {
	targets map[string]string
	expires time.Time
}

var current atomic.Pointer[snapshot]

func lookup(name string) string {
	s := current.Load()
	if s == nil || time.Now().After(s.expires) {
		return ""
	}
	return s.targets[strings.ToLower(name)]
}
func index(routes []route) map[string]string {
	out := map[string]string{}
	for _, r := range routes {
		ip, err := netip.ParseAddr(r.VMIP)
		if err != nil || !ip.Is4() || !ip.IsPrivate() || r.Type != "http" || !strings.HasSuffix(r.Hostname, ".hanasand.com") || r.Port < 1 || r.Port > 65535 {
			continue
		}
		for _, host := range r.Domains {
			if _, err := publicsuffix.EffectiveTLDPlusOne(host); err != nil || host == "pengeflyt.com" || strings.HasSuffix(host, ".pengeflyt.com") || host == "hanasand.com" || strings.HasSuffix(host, ".hanasand.com") || strings.ContainsAny(host, "*/:@%") {
				continue
			}
			out[host] = fmt.Sprintf("%s:%d", ip, r.Port)
		}
	}
	return out
}
func syncRoutes(token string) error {
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()
	req, _ := http.NewRequestWithContext(ctx, "GET", "http://127.0.0.1:3001/api/vms/internal/public-ports", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	client := http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	res, err := client.Do(req)
	if err != nil {
		return err
	}
	defer res.Body.Close()
	if res.StatusCode != 200 {
		return fmt.Errorf("inventory HTTP %d", res.StatusCode)
	}
	var routes []route
	if err = json.NewDecoder(res.Body).Decode(&routes); err != nil {
		return err
	}
	current.Store(&snapshot{index(routes), time.Now().Add(60 * time.Second)})
	return nil
}

var guestTransport = &http.Transport{
	DialContext:           (&net.Dialer{Timeout: 5 * time.Second, KeepAlive: 30 * time.Second}).DialContext,
	ResponseHeaderTimeout: 60 * time.Second, IdleConnTimeout: 30 * time.Second,
	MaxIdleConns: 100, MaxConnsPerHost: 128,
}

func serve(w http.ResponseWriter, r *http.Request) {
	name := strings.ToLower(r.Host)
	if h, p, err := net.SplitHostPort(name); err == nil && p == "443" {
		name = h
	}
	addr := lookup(name)
	if addr == "" || r.TLS == nil || !strings.EqualFold(r.TLS.ServerName, name) || r.Method == "CONNECT" {
		http.Error(w, "Domain unavailable", http.StatusMisdirectedRequest)
		return
	}
	proxy := httputil.ReverseProxy{Transport: guestTransport, Rewrite: func(p *httputil.ProxyRequest) {
		p.SetURL(&url.URL{Scheme: "http", Host: addr})
		p.Out.Host = name
		p.Out.Header.Del("X-Real-IP")
		p.Out.Header.Set("X-Forwarded-Proto", "https")
		p.Out.Header.Set("X-Forwarded-Host", name)
	}}
	capture := &responseMetrics{ResponseWriter: w}
	start := time.Now()
	proxy.ServeHTTP(capture, r)
	enqueue(hostEvent(name, addr, capture, start))
}
func main() {
	token := os.Getenv("VM_PORT_ROUTE_TOKEN")
	if token == "" {
		log.Fatal("Missing inventory credential")
	}
	go sendTraffic(token)
	go func() {
		for {
			if err := syncRoutes(token); err != nil {
				log.Print(err)
			}
			time.Sleep(5 * time.Second)
		}
	}()
	m := autocert.Manager{Cache: autocert.DirCache("/certificates"), Prompt: autocert.AcceptTOS, HostPolicy: func(_ context.Context, host string) error {
		if lookup(host) == "" {
			return errors.New("unverified domain")
		}
		return nil
	}}
	cfg := m.TLSConfig()
	cfg.MinVersion = tls.VersionTLS12
	cfg.GetCertificate = func(hello *tls.ClientHelloInfo) (*tls.Certificate, error) {
		if lookup(hello.ServerName) == "" {
			return nil, errors.New("inactive domain")
		}
		return m.GetCertificate(hello)
	}
	srv := http.Server{Addr: "127.0.0.1:24445", Handler: http.HandlerFunc(serve), TLSConfig: cfg, ReadTimeout: 5 * time.Minute, ReadHeaderTimeout: 60 * time.Second, IdleTimeout: 90 * time.Second}
	log.Fatal(srv.ListenAndServeTLS("", ""))
}
