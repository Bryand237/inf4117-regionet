sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up; ip link set eth2 up
cat > /tmp/P2.conf <<'EOF'
hostname P2
!
interface lo
 ip address 10.0.0.12/32
 ip ospf area 0
!
interface eth0
 ip address 172.16.2.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth1
 ip address 172.16.4.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth2
 ip address 172.16.5.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
router ospf
 ospf router-id 10.0.0.12
!
mpls ldp
 router-id 10.0.0.12
 !
 address-family ipv4
  discovery transport-address 10.0.0.12
  !
  interface eth0
  !
  interface eth1
  !
  interface eth2
  !
 exit-address-family
 !
!
EOF
vtysh -f /tmp/P2.conf
vtysh -c 'write memory'

# Correctif configuration LDP pour FRR 8.0 et plus
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.12' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.12' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'interface eth2' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
