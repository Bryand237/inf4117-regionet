sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up
cat > /tmp/P1.conf <<'EOF'
hostname P1
!
interface lo
 ip address 10.0.0.11/32
 ip ospf area 0
!
interface eth0
 ip address 172.16.1.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth1
 ip address 172.16.3.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 30
!
router ospf
 ospf router-id 10.0.0.11
!
mpls ldp
 router-id 10.0.0.11
 !
 address-family ipv4
  discovery transport-address 10.0.0.11
  !
  interface eth0
  !
  interface eth1
  !
 exit-address-family
 !
!
EOF
vtysh -f /tmp/P1.conf
vtysh -c 'write memory'

# Correctif configuration LDP pour FRR 8.0 et plus
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.11' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.11' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
