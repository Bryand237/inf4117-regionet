# Configuration for OSPF

cat > /tmp/ospf.conf <<'EOF'
router ospf
 ospf router-id 2.2.2.2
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
      gre {
        mode = transport
        esp_proposals = aes256gcm16-ecp256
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
