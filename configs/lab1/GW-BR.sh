mkdir -p /etc/swanctl
cat > /etc/swanctl/swanctl.conf <<'EOF'
connections {
  hq-br {
    version = 2
    local_addrs = 203.0.113.1
    remote_addrs = 198.51.100.1
    proposals = aes256gcm16-prfsha256-ecp256
    local {
      auth = psk
      id = br
    }
    remote {
      auth = psk
      id = hq
    }
    children {
      lan {
        local_ts = 10.20.1.0/24
        remote_ts = 10.10.1.0/24
        esp_proposals = aes256gcm16-ecp256
        mode = tunnel
        start_action = none
      }
    }
  }
}
secrets {
  ike-hq-br {
    id-1 = hq
    id-2 = br
    secret = Cle-TP-Seance04
  }
}
EOF