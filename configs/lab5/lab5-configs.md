# Laboratoire 5 : configurations de l'extranet (serveur commun)

Chaque bloc est à coller **en entier** dans la console du nœud indiqué. Le laboratoire a trois temps : le montage du support (variante 1), le constat d'un conflit, puis une correction (variante 2).

**Avant de commencer**, sur PE2 et sur SRV (qui démarre pour la première fois) : `vtysh -c 'show version'` doit répondre sans « failed to connect to any daemons ». Sinon : `/usr/lib/frr/frrinit.sh start`, attendre 5 secondes, recommencer.

Les configurations FRR sont saisies avec `vtysh <<'EOF' ... EOF` (lignes exécutées une à une). Après chaque bloc, `vtysh -c 'show running-config'` permet de vérifier qu'aucune ligne n'a été refusée.

## Valeurs du serveur

| Élément | Valeur |
|---|---|
| Nœud | SRV (AS 65900), raccordé à PE2 eth2 |
| Lien PE—serveur | 192.168.99.0/30 (PE2 .1, SRV .2) |
| LAN du serveur | 10.9.9.0/24, SRV en .9 (sur `lo`) |
| VRF | SERVICES (table Linux 30) |
| RD / RT d'export | 65010:999 |

## 1. PE2 : VRF SERVICES

```bash
# VRF Linux (rattacher l'interface à la VRF AVANT de lui donner une adresse)
ip link add SERVICES type vrf table 30
ip link set SERVICES up
ip link set eth2 master SERVICES; ip link set eth2 up
sh /usr/local/bin/mpls-init.sh

# Configuration FRR
vtysh <<'EOF'
configure terminal
interface eth2 vrf SERVICES
 ip address 192.168.99.1/30
exit
router bgp 65010 vrf SERVICES
 bgp router-id 10.0.0.2
 no bgp default ipv4-unicast
 no bgp ebgp-requires-policy
 neighbor 192.168.99.2 remote-as 65900
 address-family ipv4 unicast
  neighbor 192.168.99.2 activate
  label vpn export auto
  rd vpn export 65010:999
  rt vpn import 65010:100 65010:200
  rt vpn export 65010:999
  export vpn
  import vpn
 exit-address-family
exit
end
write memory
EOF
```

## 2. SRV : le serveur, configuré comme un CE

```bash
ip link set eth0 up
/usr/lib/frr/frrinit.sh start
vtysh <<'EOF'
configure terminal
hostname SRV
interface eth0
 ip address 192.168.99.2/30
exit
interface lo
 ip address 10.9.9.9/24
exit
router bgp 65900
 bgp router-id 10.9.9.9
 no bgp ebgp-requires-policy
 neighbor 192.168.99.1 remote-as 65010
 address-family ipv4 unicast
  network 10.9.9.0/24
 exit-address-family
exit
end
write memory
EOF
```

Vérification sur PE2 : `vtysh -c 'show bgp vrf SERVICES summary'` doit montrer le voisin `192.168.99.2` en **Established**.

## 3. Variante 1 (corrigé du support) : les VRF clientes importent aussi 65010:999

À coller sur **PE1** puis sur **PE3** :

```bash
vtysh <<'EOF'
configure terminal
router bgp 65010 vrf AGRO
 address-family ipv4 unicast
  rt vpn import 65010:100 65010:999
 exit-address-family
exit
router bgp 65010 vrf MEDC
 address-family ipv4 unicast
  rt vpn import 65010:200 65010:999
 exit-address-family
exit
end
write memory
EOF
```

Tests (attendre une dizaine de secondes après la configuration) :

```bash
# sur CE-A2
ping -c 3 -I 10.1.2.1 10.9.9.9    # doit réussir
ping -c 3 -I 10.1.2.1 10.1.3.1    # doit échouer (pas de fuite vers M2)

# sur CE-M2
ping -c 3 -I 10.1.3.1 10.9.9.9    # doit réussir
```

### Constat du conflit

Les deux sites A1 et M1 ont la même plage `10.1.1.0/24`, et la VRF SERVICES importe les deux routes. Depuis CE-A1, puis depuis CE-M1 :

```bash
ping -c 3 -I 10.1.1.1 10.9.9.9
```

Sur **PE2** :

```bash
vtysh -c 'show bgp vrf SERVICES ipv4 unicast 10.1.1.0/24'
vtysh -c 'show ip route vrf SERVICES 10.1.1.0/24'
```

Résultat attendu (analyse, non un fait du support) : deux chemins dont **un seul est le meilleur**, et un seul prochain saut retenu dans la table de routage. Les réponses du serveur ne reviennent donc que vers un seul des deux clients.

## 4. Variante 2 (correction) : l'extranet se limite à A2 et M2

Les sites A2 et M2 ont des plages distinctes (`10.1.2.0/24` et `10.1.3.0/24`) : on leur donne des RT propres.

Sur **PE3** :

```bash
vtysh <<'EOF'
configure terminal
router bgp 65010 vrf AGRO
 address-family ipv4 unicast
  rt vpn import 65010:100 65010:999
  rt vpn export 65010:100 65010:111
 exit-address-family
exit
router bgp 65010 vrf MEDC
 address-family ipv4 unicast
  rt vpn import 65010:200 65010:999
  rt vpn export 65010:200 65010:211
 exit-address-family
exit
end
write memory
EOF
```

Sur **PE1** (retour à l'isolation simple, sans `65010:999`) :

```bash
vtysh <<'EOF'
configure terminal
router bgp 65010 vrf AGRO
 address-family ipv4 unicast
  rt vpn both 65010:100
 exit-address-family
exit
router bgp 65010 vrf MEDC
 address-family ipv4 unicast
  rt vpn both 65010:200
 exit-address-family
exit
end
write memory
EOF
```

Sur **PE2** :

```bash
vtysh <<'EOF'
configure terminal
router bgp 65010 vrf SERVICES
 address-family ipv4 unicast
  rt vpn import 65010:111 65010:211
 exit-address-family
exit
end
write memory
EOF
```

Vérifications (attendre une trentaine de secondes) :

```bash
# sur CE-A2 et CE-M2 : doivent réussir
ping -c 3 -I 10.1.2.1 10.9.9.9
ping -c 3 -I 10.1.3.1 10.9.9.9

# sur CE-A1 et CE-M1 : doivent échouer vers le serveur
ping -c 3 -I 10.1.1.1 10.9.9.9
# ...mais réussir vers leur propre site distant
ping -c 3 -I 10.1.1.1 10.1.2.1     # sur CE-A1
ping -c 3 -I 10.1.1.1 10.1.3.1     # sur CE-M1

# sur CE-A2 : ne doit toujours pas voir M2
ping -c 3 -I 10.1.2.1 10.1.3.1

# sur PE2 : la table de SERVICES ne contient plus que 10.1.2.0/24 et 10.1.3.0/24 (plus le serveur)
vtysh -c 'show ip route vrf SERVICES'
```
