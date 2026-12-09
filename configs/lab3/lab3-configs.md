# Laboratoire 3 : configurations du cœur (OSPF + LDP)

Chaque bloc est à coller **en entier** dans la console du routeur indiqué. Il fait quatre choses :

1. lance `mpls-init.sh` (MPLS actif dans le noyau pour ce nœud) ;
2. active les interfaces ;
3. écrit la configuration FRR dans `/tmp/<routeur>.conf` et l'applique avec `vtysh -f` ;
4. sauvegarde la configuration avec `write memory`.

Configurer les **six** routeurs avant de lancer les vérifications : un voisin OSPF ou LDP n'existe que si les deux extrémités du lien sont configurées.

L'avertissement `Can't open configuration file /etc/frr/vtysh.conf` est sans conséquence (`touch /etc/frr/vtysh.conf` le fait disparaître).

| Routeur | Loopback et router-id | eth0 | eth1 | eth2 |
|---|---|---|---|---|
| PE1 | 10.0.0.1 | 172.16.1.1/30, coût 10 (vers P1) | 172.16.2.1/30, coût 10 (vers P2) | réservé client |
| P1 | 10.0.0.11 | 172.16.1.2/30, coût 10 | 172.16.3.1/30, coût 30 | — |
| P2 | 10.0.0.12 | 172.16.2.2/30, coût 10 | 172.16.4.1/30, coût 10 | 172.16.5.1/30, coût 10 |
| P3 | 10.0.0.13 | 172.16.3.2/30, coût 30 | 172.16.6.1/30, coût 10 | 172.16.7.1/30, coût 10 |
| PE2 | 10.0.0.2 | 172.16.4.2/30, coût 10 | 172.16.6.2/30, coût 10 | réservé serveur |
| PE3 | 10.0.0.3 | 172.16.5.2/30, coût 10 | 172.16.7.2/30, coût 10 | réservé client |

## PE1

```bash
sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up
cat > /tmp/PE1.conf <<'EOF'
hostname PE1
!
interface lo
 ip address 10.0.0.1/32
 ip ospf area 0
!
interface eth0
 ip address 172.16.1.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth1
 ip address 172.16.2.1/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
router ospf
 ospf router-id 10.0.0.1
!
mpls ldp
 router-id 10.0.0.1
 !
 address-family ipv4
  discovery transport-address 10.0.0.1
  !
  interface eth0
  !
  interface eth1
  !
 exit-address-family
 !
!
EOF
vtysh -f /tmp/PE1.conf
vtysh -c 'write memory'
```

## P1

```bash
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
```

## P2

```bash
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
```

## P3

```bash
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
```

## PE2

```bash
sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up
cat > /tmp/PE2.conf <<'EOF'
hostname PE2
!
interface lo
 ip address 10.0.0.2/32
 ip ospf area 0
!
interface eth0
 ip address 172.16.4.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth1
 ip address 172.16.6.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
router ospf
 ospf router-id 10.0.0.2
!
mpls ldp
 router-id 10.0.0.2
 !
 address-family ipv4
  discovery transport-address 10.0.0.2
  !
  interface eth0
  !
  interface eth1
  !
 exit-address-family
 !
!
EOF
vtysh -f /tmp/PE2.conf
vtysh -c 'write memory'
```

## PE3

```bash
sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up
cat > /tmp/PE3.conf <<'EOF'
hostname PE3
!
interface lo
 ip address 10.0.0.3/32
 ip ospf area 0
!
interface eth0
 ip address 172.16.5.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
interface eth1
 ip address 172.16.7.2/30
 ip ospf area 0
 ip ospf network point-to-point
 ip ospf cost 10
!
router ospf
 ospf router-id 10.0.0.3
!
mpls ldp
 router-id 10.0.0.3
 !
 address-family ipv4
  discovery transport-address 10.0.0.3
  !
  interface eth0
  !
  interface eth1
  !
 exit-address-family
 !
!
EOF
vtysh -f /tmp/PE3.conf
vtysh -c 'write memory'
```
