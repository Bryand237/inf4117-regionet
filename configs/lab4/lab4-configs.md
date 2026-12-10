# Laboratoire 4 : configurations du L3VPN (VRF, RD, RT, VPNv4)

Chaque bloc est à coller **en entier** dans la console du nœud indiqué. Ordre conseillé : **PE1, PE3, PE2**, puis les **quatre CE**, puis les vérifications.

Démarrer les nœuds CE-A1, CE-M1, CE-A2 et CE-M2 en plus des six routeurs du cœur. SRV reste éteint (il arrive au laboratoire 5).

**Méthode.** Les configurations FRR sont saisies avec `vtysh <<'EOF' ... EOF` : les lignes sont exécutées une à une, comme une saisie manuelle dans `vtysh`. Au laboratoire 3, le chargement d'un bloc imbriqué avec `vtysh -f` avait été partiellement refusé par FRR 8.4. Après chaque bloc, vérifier avec `vtysh -c 'show running-config'` qu'aucune ligne n'a été refusée.

**Précaution ajoutée au guide.** Après la création des VRF, `mpls-init.sh` est relancé pour activer aussi le MPLS en entrée sur les périphériques VRF, qui n'existaient pas au premier lancement. La commande peut être relancée sans risque.

## Tableaux de référence

| Site | CE (AS) | Raccordé à | Lien PE—CE | LAN du site (sur `lo` du CE) | VRF | RD et RT |
|---|---|---|---|---|---|---|
| A1 AgroCam | CE-A1 (65101) | PE1 eth2 | 192.168.11.0/30 (PE .1, CE .2) | 10.1.1.0/24, CE en .1 | AGRO | 65010:100 |
| M1 MedCentre | CE-M1 (65201) | PE1 eth3 | 192.168.12.0/30 (PE .1, CE .2) | 10.1.1.0/24, CE en .1 | MEDC | 65010:200 |
| A2 AgroCam | CE-A2 (65102) | PE3 eth2 | 192.168.21.0/30 (PE .1, CE .2) | 10.1.2.0/24, CE en .1 | AGRO | 65010:100 |
| M2 MedCentre | CE-M2 (65202) | PE3 eth3 | 192.168.22.0/30 (PE .1, CE .2) | 10.1.3.0/24, CE en .1 | MEDC | 65010:200 |

Les VRF Linux : `AGRO` = table 10, `MEDC` = table 20.

## PE1

```bash
# 1. VRF Linux (rattacher l'interface à la VRF AVANT de lui donner une adresse)
ip link add AGRO type vrf table 10
ip link add MEDC type vrf table 20
ip link set AGRO up; ip link set MEDC up
ip link set eth2 master AGRO; ip link set eth3 master MEDC
ip link set eth2 up; ip link set eth3 up
# Réactive le MPLS en entrée sur tous les équipements, VRF comprises (précaution)
sh /usr/local/bin/mpls-init.sh
# Lancer les images FRR
/usr/lib/frr/frrinit.sh start

# 2. Configuration FRR
vtysh <<'EOF'
configure terminal
interface eth2 vrf AGRO
 ip address 192.168.11.1/30
exit
interface eth3 vrf MEDC
 ip address 192.168.12.1/30
exit
router bgp 65010
 bgp router-id 10.0.0.1
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 10.0.0.2 remote-as 65010
 neighbor 10.0.0.2 update-source lo
 neighbor 10.0.0.3 remote-as 65010
 neighbor 10.0.0.3 update-source lo
 address-family ipv4 vpn
  neighbor 10.0.0.2 activate
  neighbor 10.0.0.3 activate
 exit-address-family
exit
router bgp 65010 vrf AGRO
 bgp router-id 10.0.0.1
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 192.168.11.2 remote-as 65101
 address-family ipv4 unicast
  neighbor 192.168.11.2 activate
  label vpn export auto
  rd vpn export 65010:100
  rt vpn both 65010:100
  export vpn
  import vpn
 exit-address-family
exit
router bgp 65010 vrf MEDC
 bgp router-id 10.0.0.1
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 192.168.12.2 remote-as 65201
 address-family ipv4 unicast
  neighbor 192.168.12.2 activate
  label vpn export auto
  rd vpn export 65010:200
  rt vpn both 65010:200
  export vpn
  import vpn
 exit-address-family
exit
end
write memory
EOF
```

## PE3

```bash
# 1. VRF Linux (rattacher l'interface à la VRF AVANT de lui donner une adresse)
ip link add AGRO type vrf table 10
ip link add MEDC type vrf table 20
ip link set AGRO up; ip link set MEDC up
ip link set eth2 master AGRO; ip link set eth3 master MEDC
ip link set eth2 up; ip link set eth3 up
# Réactive le MPLS en entrée sur tous les équipements, VRF comprises (précaution)
sh /usr/local/bin/mpls-init.sh
# Lancer les images FRR
/usr/lib/frr/frrinit.sh start

# 2. Configuration FRR
vtysh <<'EOF'
configure terminal
interface eth2 vrf AGRO
 ip address 192.168.21.1/30
exit
interface eth3 vrf MEDC
 ip address 192.168.22.1/30
exit
router bgp 65010
 bgp router-id 10.0.0.3
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 10.0.0.1 remote-as 65010
 neighbor 10.0.0.1 update-source lo
 neighbor 10.0.0.2 remote-as 65010
 neighbor 10.0.0.2 update-source lo
 address-family ipv4 vpn
  neighbor 10.0.0.1 activate
  neighbor 10.0.0.2 activate
 exit-address-family
exit
router bgp 65010 vrf AGRO
 bgp router-id 10.0.0.3
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 192.168.21.2 remote-as 65102
 address-family ipv4 unicast
  neighbor 192.168.21.2 activate
  label vpn export auto
  rd vpn export 65010:100
  rt vpn both 65010:100
  export vpn
  import vpn
 exit-address-family
exit
router bgp 65010 vrf MEDC
 bgp router-id 10.0.0.3
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 192.168.22.2 remote-as 65202
 address-family ipv4 unicast
  neighbor 192.168.22.2 activate
  label vpn export auto
  rd vpn export 65010:200
  rt vpn both 65010:200
  export vpn
  import vpn
 exit-address-family
exit
end
write memory
EOF
```

## PE2

```bash
# Configuration FRR (aucune VRF sur PE2 avant le laboratoire 5)
# Lancer les images FRR
/usr/lib/frr/frrinit.sh start
vtysh <<'EOF'
configure terminal
router bgp 65010
 bgp router-id 10.0.0.2
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 10.0.0.1 remote-as 65010
 neighbor 10.0.0.1 update-source lo
 neighbor 10.0.0.3 remote-as 65010
 neighbor 10.0.0.3 update-source lo
 address-family ipv4 vpn
  neighbor 10.0.0.1 activate
  neighbor 10.0.0.3 activate
 exit-address-family
exit
end
write memory
EOF
```

## CE-A1

```bash
/usr/lib/frr/frrinit.sh start
ip link set eth0 up
vtysh <<'EOF'
configure terminal
hostname CE-A1
interface eth0
 ip address 192.168.11.2/30
exit
interface lo
 ip address 10.1.1.1/24
exit
router bgp 65101
 bgp router-id 10.1.1.1
 no bgp ebgp-requires-policy
 neighbor 192.168.11.1 remote-as 65010
 address-family ipv4 unicast
  network 10.1.1.0/24
 exit-address-family
exit
end
write memory
EOF
```

## CE-M1

```bash
/usr/lib/frr/frrinit.sh start
ip link set eth0 up
vtysh <<'EOF'
configure terminal
hostname CE-M1
interface eth0
 ip address 192.168.12.2/30
exit
interface lo
 ip address 10.1.1.1/24
exit
router bgp 65201
 bgp router-id 10.1.1.1
 no bgp ebgp-requires-policy
 neighbor 192.168.12.1 remote-as 65010
 address-family ipv4 unicast
  network 10.1.1.0/24
 exit-address-family
exit
end
write memory
EOF
```

## CE-A2

```bash
/usr/lib/frr/frrinit.sh start
ip link set eth0 up
vtysh <<'EOF'
configure terminal
hostname CE-A2
interface eth0
 ip address 192.168.21.2/30
exit
interface lo
 ip address 10.1.2.1/24
exit
router bgp 65102
 bgp router-id 10.1.2.1
 no bgp ebgp-requires-policy
 neighbor 192.168.21.1 remote-as 65010
 address-family ipv4 unicast
  network 10.1.2.0/24
 exit-address-family
exit
end
write memory
EOF
```

## CE-M2

```bash
/usr/lib/frr/frrinit.sh start
ip link set eth0 up
vtysh <<'EOF'
configure terminal
hostname CE-M2
interface eth0
 ip address 192.168.22.2/30
exit
interface lo
 ip address 10.1.3.1/24
exit
router bgp 65202
 bgp router-id 10.1.3.1
 no bgp ebgp-requires-policy
 neighbor 192.168.22.1 remote-as 65010
 address-family ipv4 unicast
  network 10.1.3.0/24
 exit-address-family
exit
end
write memory
EOF
```

## Vérifications

Sur **PE1** :

```bash
vtysh -c 'show bgp ipv4 vpn summary'
vtysh -c 'show bgp ipv4 vpn'
vtysh -c 'show ip route vrf AGRO'
vtysh -c 'show ip route vrf MEDC'
```

Tests de bout en bout :

```bash
# sur CE-A1
ping -c 3 -I 10.1.1.1 10.1.2.1    # site A2 : doit réussir
ping -c 3 -I 10.1.1.1 10.1.3.1    # site M2 : doit échouer

# sur CE-M1
ping -c 3 -I 10.1.1.1 10.1.3.1    # site M2 : doit réussir
ping -c 3 -I 10.1.1.1 10.1.2.1    # site A2 : doit échouer
```

## Expérience de la question 2 (RT d'import)

Sur **PE1**, remplacer l'import de la VRF AGRO, puis tester le ping de CE-A1 vers CE-A2 :

```bash
vtysh <<'EOF'
configure terminal
router bgp 65010 vrf AGRO
 address-family ipv4 unicast
  rt vpn import 65010:999
 exit-address-family
exit
end
EOF
```

Le ping de CE-A1 vers CE-A2 doit échouer. Remettre ensuite la configuration d'origine et attendre quelques secondes :

```bash
vtysh <<'EOF'
configure terminal
router bgp 65010 vrf AGRO
 address-family ipv4 unicast
  rt vpn both 65010:100
 exit-address-family
exit
end
write memory
EOF
```
