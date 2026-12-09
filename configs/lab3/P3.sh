sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up; ip link set eth2 up
cat > /tmp/P3.conf <<'EOF'
hostname P3
!
interface lo
 ip address 10.0.0.13/32
 ip ospf area 0
!
interface eth0
 ip address 172.16.3.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 30
!
interface eth1
 ip address 172.16.6.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth2
 ip address 172.16.7.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
router ospf
 ospf router-id 10.0.0.13
!
mpls ldp
 router-id 10.0.0.13
 !
 address-family ipv4
  discovery transport-address 10.0.0.13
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
vtysh -f /tmp/P3.conf
vtysh -c 'write memory'

# Correctif configuration LDP pour FRR 8.0 et plus
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.13' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.13' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'interface eth2' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
