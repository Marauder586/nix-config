# Tailscale VPN daemon. Importing this is what turns it on for a host.
{...}: {
  flake.modules.nixos.networking = {
    services.tailscale.enable = true;

    # Stop tailnet-sourced packets leaking out of physical interfaces.
    #
    # Without an exit node, a socket bound to the tailscale0 address
    # (100.64.x / fd7a:115c:a1e0::) that sends to a public IP has no route
    # in Tailscale's table 52, so the kernel falls through to the main
    # table and sends it out the Wi-Fi/Ethernet default route with the
    # tailnet source address still on it. The home router NATs it anyway.
    #
    # Chromium/Electron WebRTC gathers an ICE candidate on every interface,
    # tailscale0 included, so Discord voice (Vesktop, Chromium) sent STUN
    # from 100.64.0.50 out wlp15s0. Discord's ICE-lite server saw it as a
    # second valid candidate from the same public IP, latched onto it, and
    # sent its DTLS replies to a mapping that ends at 100.64.0.50 arriving
    # on wlp15s0 — dropped. Result: voice stuck at "DTLS connecting", while
    # Firefox (which doesn't gather on tun interfaces) worked fine.
    # Confirmed by packet capture: STUN answered, DTLS ClientHello never.
    #
    # Rejecting these at OUTPUT makes the tailscale0 candidate fail locally
    # so ICE only ever uses the real interface. Loopback and tailscale0
    # itself are left alone (reaching your own tailnet IP goes via lo).
    networking.firewall = {
      extraCommands = ''
        iptables -w -D OUTPUT -s 100.64.0.0/10 -j ts-leak 2>/dev/null || true
        ip6tables -w -D OUTPUT -s fd7a:115c:a1e0::/48 -j ts-leak 2>/dev/null || true
        for ipt in iptables ip6tables; do
          $ipt -w -F ts-leak 2>/dev/null || true
          $ipt -w -X ts-leak 2>/dev/null || true
          $ipt -w -N ts-leak
          $ipt -w -A ts-leak -o tailscale0 -j RETURN
          $ipt -w -A ts-leak -o lo -j RETURN
          $ipt -w -A ts-leak -j REJECT
        done
        iptables -w -I OUTPUT -s 100.64.0.0/10 -j ts-leak
        ip6tables -w -I OUTPUT -s fd7a:115c:a1e0::/48 -j ts-leak
      '';
      extraStopCommands = ''
        iptables -w -D OUTPUT -s 100.64.0.0/10 -j ts-leak 2>/dev/null || true
        ip6tables -w -D OUTPUT -s fd7a:115c:a1e0::/48 -j ts-leak 2>/dev/null || true
        for ipt in iptables ip6tables; do
          $ipt -w -F ts-leak 2>/dev/null || true
          $ipt -w -X ts-leak 2>/dev/null || true
        done
      '';
    };
  };
}
