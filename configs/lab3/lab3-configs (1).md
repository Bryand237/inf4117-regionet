# Laboratoire 3 : configurations du cœur (OSPF + LDP)

Chaque bloc est à coller **en entier** dans la console du routeur indiqué. Il fait cinq choses :

1. lance `mpls-init.sh` (MPLS actif dans le noyau pour ce nœud) ;
2. active les interfaces ;
3. écrit la configuration des interfaces et d'OSPF dans `/tmp/<routeur>.conf` et l'applique avec `vtysh -f` ;
4. configure **LDP** avec une commande `vtysh -c` séparée (voir la note ci-dessous) ;
5. sauvegarde la configuration avec `write memory`.

Configurer les **six** routeurs avant de lancer les vérifications : un voisin OSPF ou LDP n'existe que si les deux extrémités du lien sont configurées.

L'avertissement `Can't open configuration file /etc/frr/vtysh.conf` est sans conséquence (`touch /etc/frr/vtysh.conf` le fait disparaître).

**Pourquoi LDP est configuré à part.** Chargé depuis un fichier avec `vtysh -f`, le bloc `mpls ldp` (version 8.4 de FRR) était refusé aux lignes `address-family ipv4`, `discovery transport-address` et `exit-address-family` : LDP n'avait alors aucune interface activée et `show mpls ldp discovery` restait vide. Saisie ligne par ligne dans `vtysh`, avec un `exit` après chaque `interface`, la même configuration est acceptée. La commande `vtysh -c ...` ci-dessous enchaîne exactement ces lignes.

## Correctif rapide (OSPF déjà configuré, LDP à refaire)

À coller sur le routeur concerné. Cette commande peut être relancée sans risque.

**PE1**

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.1' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.1' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```

**P1**

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.11' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.11' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```

**P2**

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.12' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.12' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'interface eth2' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```

**P3**

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.13' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.13' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'interface eth2' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```

**PE2**

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.2' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.2' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```

**PE3**

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.3' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.3' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```

Si la commande est refusée, saisir les lignes à la main :

```
vtysh
configure terminal
mpls ldp
router-id <router-id>
address-family ipv4
discovery transport-address <router-id>
interface eth0
exit
interface eth1
exit
exit-address-family
end
write memory
exit
```

(ajouter `interface eth2` puis `exit` pour P2 et P3).

## Tableau des valeurs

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
EOF
vtysh -f /tmp/PE1.conf
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.1' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.1' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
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
EOF
vtysh -f /tmp/P1.conf
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.11' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.11' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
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
EOF
vtysh -f /tmp/P2.conf
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.12' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.12' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'interface eth2' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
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
EOF
vtysh -f /tmp/P3.conf
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.13' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.13' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'interface eth2' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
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
EOF
vtysh -f /tmp/PE2.conf
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.2' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.2' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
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
EOF
vtysh -f /tmp/PE3.conf
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.3' -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.3' -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' -c 'exit-address-family' -c 'end' -c 'write memory'
```
