# Premiere configuration for GW-HQ

cat > /tmp/ospf.conf <<'EOF'
router ospf
 ospf router-id 1.1.1.1
!
interface gre1
 ip ospf area 0
 ip ospf network point-to-point
!
interface lo
 ip ospf area 0
EOF
vtysh -f /tmp/ospf.conf

# Configuration for IPsec tunnel

cat > /etc/swanctl/swanctl.conf <<'EOF'
connections {
  gre-ipsec {
    version = 2
    local_addrs = 198.51.100.1
    remote_addrs = 203.0.113.1
    proposals = aes256gcm16-prfsha256-ecp256
    local {
      auth = psk
      id = hq
    }
    remote {
      auth = psk
      id = br
    }
    children {
      gre {
        mode = transport
        esp_proposals = aes256gcm16-ecp256
        start_action = start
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