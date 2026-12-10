# Laboratoire 5 : extranet vers le serveur commun

**Durée prévue :** 45 min · **Date :** `10/12/2026` · **Statut :** terminé

## Objectif

Donner aux deux clients l'accès à un **serveur de mise à jour commun**, sans qu'ils se voient entre eux (tâche 2, diapositives 23 et 38), puis découvrir ce que cache la plage `10.1.1.0/24` partagée par les sites A1 et M1.

Le laboratoire a trois temps :

1. **Variante 1** : le montage du support (corrigé de la tâche 2).
2. **Constat d'un conflit** : la VRF du serveur reçoit deux routes pour le même préfixe `10.1.1.0/24`.
3. **Variante 2** : une correction, qui limite l'extranet aux sites dont les plages ne se chevauchent pas.

Il s'appuie sur le L3VPN du [laboratoire 4](lab4.md).

## Topologie

Le serveur est raccordé à PE2, qui n'avait jusqu'ici qu'une session iBGP VPNv4.

| Élément | Valeur |
|---|---|
| Nœud | SRV (AS 65900), raccordé à PE2 eth2 |
| Lien PE—serveur | 192.168.99.0/30 (PE2 .1, SRV .2) |
| LAN du serveur | 10.9.9.0/24, SRV en .9 (sur `lo`) |
| VRF | SERVICES (table Linux 30) |
| RD | 65010:999 |

Les sites clients sont ceux du laboratoire 4 :

| Site | Plage | PE | VRF |
|---|---|---|---|
| A1 AgroCam | 10.1.1.0/24 | PE1 | AGRO |
| M1 MedCentre | 10.1.1.0/24 | PE1 | MEDC |
| A2 AgroCam | 10.1.2.0/24 | PE3 | AGRO |
| M2 MedCentre | 10.1.3.0/24 | PE3 | MEDC |

A1 et M1 ont la **même plage** : c'est la source du conflit. A2 et M2 ont des plages distinctes.

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| FRR | 8.4 (`FRRouting 8.4_git`) |
| Nœuds démarrés | PE1, PE2, PE3, P1, P2, P3, CE-A1, CE-M1, CE-A2, CE-M2, SRV |

Toutes les commandes du laboratoire sont dans [`lab5-configs.md`](lab5-configs.md).

## Étape 0 : vérifier les prérequis

- Le cœur et le VPN du laboratoire 4 fonctionnent encore (un ping de CE-A1 vers CE-A2 réussit).
- FRR tourne sur PE2 et sur SRV : `vtysh -c 'show version'` répond sans « failed to connect to any daemons ».

## Étape 1 : raccorder le serveur

Sur **PE2**, création de la VRF SERVICES et de son instance BGP :

```bash
ip link add SERVICES type vrf table 30
ip link set SERVICES up
ip link set eth2 master SERVICES; ip link set eth2 up
sh /usr/local/bin/mpls-init.sh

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

Sur **SRV**, configuré comme un CE (AS 65900) :

```bash
ip link set eth0 up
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

Contrôle : `vtysh -c 'show bgp vrf SERVICES summary'` sur PE2 montre le voisin `192.168.99.2` en **Established**.

**Résultat obtenu :** 
```bash
IPv4 Unicast Summary (VRF SERVICES):
BGP router identifier 10.0.0.2, local AS number 65010 vrf-id 5
BGP table version 18
RIB entries 5, using 960 bytes of memory
Peers 1, using 717 KiB of memory

Neighbor        V         AS   MsgRcvd   MsgSent   TblVer  InQ OutQ  Up/Down State/PfxRcd   PfxSnt Desc
192.168.99.2    4      65900        59        59        0    0    0 00:47:48            1        3 N/A

Total number of neighbors 1
```

## Étape 2 : variante 1 (corrigé du support)

Les VRF clientes importent aussi le RT du serveur, `65010:999`. Sur **PE1** et **PE3** :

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

Tests :

| Depuis | Commande | Attendu | Résultat obtenu |
|---|---|---|---|
| CE-A2 | `ping -c 3 -I 10.1.2.1 10.9.9.9` | réussit | `100% reçu` |
| CE-M2 | `ping -c 3 -I 10.1.3.1 10.9.9.9` | réussit | `100% reçu` |
| CE-A2 | `ping -c 3 -I 10.1.2.1 10.1.3.1` | **échoue** (pas de fuite entre clients) | échoue, après correction (voir « Problèmes rencontrés ») |

Relevé sur PE3, table de la VRF AGRO (variante 1) : la route `10.9.9.0/24` est apprise via `10.0.0.2` (PE2) avec le **label VPN 144**, et PE3 dispose de deux chemins de transport de même coût (label 18 par P2, label 19 par P3). La table ne contient pas `10.1.3.0/24` : AgroCam n'a aucune route vers M2.

## Étape 3 : constat du conflit

Les sites A1 et M1 ont la même plage `10.1.1.0/24`, et la VRF SERVICES importe **les deux routes** (RT `65010:100` et `65010:200`). Depuis CE-A1, puis depuis CE-M1 :

```bash
ping -c 3 -I 10.1.1.1 10.9.9.9
```

Sur **PE2** :

```bash
vtysh -c 'show bgp vrf SERVICES ipv4 unicast 10.1.1.0/24'
vtysh -c 'show ip route vrf SERVICES 10.1.1.0/24'
```

Résultat attendu (une **analyse**, pas un fait du support : le corrigé de la diapositive 43 ne prévoit pas ce cas) :

- deux chemins pour `10.1.1.0/24`, dont **un seul est le meilleur** ;
- un seul prochain saut retenu dans la table de routage de SERVICES ;
- les réponses du serveur ne reviennent donc que vers **un seul des deux clients**. Les réponses destinées à l'autre sont envoyées vers le mauvais site.

**Résultat obtenu :** 
```bash
BGP routing table entry for 10.1.1.0/24, version 4
Paths: (2 available, best #2, vrf SERVICES)
  Advertised to non peer-group peers:
  192.168.99.2
  Imported from 65010:200:10.1.1.0/24
  65201
    10.0.0.1 (metric 20) from 0.0.0.0 (10.0.0.2) vrf default(0) announce-nh-self
      Origin IGP, metric 0, localpref 100, valid, sourced, local
      Extended Community: RT:65010:200
      Remote label: 17
      Last update: Thu Dec 10 11:21:50 2026
  Imported from 65010:100:10.1.1.0/24
  65101
    10.0.0.1 (metric 20) from 0.0.0.0 (10.0.0.2) vrf default(0) announce-nh-self
      Origin IGP, metric 0, localpref 100, valid, sourced, local, best (Nothing left to compare)
      Extended Community: RT:65010:100
      Remote label: 16
      Last update: Thu Dec 10 11:21:50 2026
```
```bash
Routing entry for 10.1.1.0/24
  Known via "bgp", distance 20, metric 0, vrf SERVICES, best
  Last update 00:04:25 ago
    10.0.0.1(vrf default) (recursive), label 16, weight 1
  *   172.16.4.1, via eth0(vrf default), label 16/16, weight 1
```

## Étape 4 : variante 2 (correction)

L'extranet se limite aux sites A2 et M2, grâce à des RT propres à ces deux VRF.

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

Vérifications :

| Test | Attendu |
|---|---|
| CE-A2 → `10.9.9.9` et CE-M2 → `10.9.9.9` | réussissent |
| CE-A1 → `10.9.9.9` et CE-M1 → `10.9.9.9` | **échouent** |
| CE-A1 → `10.1.2.1` et CE-M1 → `10.1.3.1` | réussissent (sites propres) |
| CE-A1 ↔ CE-M1, CE-A2 ↔ CE-M2 | **échouent** (isolation) |
| `show ip route vrf SERVICES` sur PE2 | `10.1.2.0/24` et `10.1.3.0/24`, plus le serveur (plus de `10.1.1.0/24`) |

Relevé sur **PE2**, table de la VRF SERVICES (variante 2) :

| Préfixe | Prochain saut | Label VPN | Transport via P2 (eth0, 172.16.4.1) | Transport via P3 (eth1, 172.16.6.1) |
|---|---|---|---|---|
| `10.1.2.0/24` (A2, AgroCam) | 10.0.0.3 (PE3) | 16 | 17 | 23 |
| `10.1.3.0/24` (M2, MedCentre) | 10.0.0.3 (PE3) | 17 | 17 | 23 |
| `10.9.9.0/24` (serveur) | 192.168.99.2 (eBGP, eth2) | n/a | n/a | n/a |
| `192.168.99.0/30` | lien connecté (eth2) | n/a | n/a | n/a |

Comme au laboratoire 4, le label de transport vers PE3 est le même pour les deux clients, et le label VPN est différent. `10.1.1.0/24` a bien disparu de la table.

## Étape 5 : capture Wireshark

Capture du lien **L4** (P2 — PE2), filtre `mpls`, pendant un ping vers le serveur depuis CE-A1 ou CE-M1 (variante 1) : leur chemin vers PE2 passe par P2.

| Capture | Fichier |
|---|---|
| L4 | [`lab5-L4.pcapng`](../captures/lab5-L4.pcapng) |

Observation attendue : le **label VPN de la VRF SERVICES**, seul (P2 est l'avant-dernier saut et retire le label de transport). Le label observé : `16`.

Les sites A2 et M2 ont **deux chemins de même coût (20)** vers PE2, par P2 (L5 puis L4) ou par P3 (L7 puis L6). Si L4 reste vide pour eux, capturer L6 (P3 — PE2).

## Questions du compte rendu

### 1. Pourquoi la variante 2 supprime-t-elle le conflit ? Quel prix paie-t-on ? Quelles solutions permettraient de servir tous les sites ?

**Pourquoi le conflit disparaît.** Le conflit venait de ce que la VRF SERVICES recevait **deux routes pour le même préfixe** `10.1.1.0/24` (celle d'A1 et celle de M1). Elle n'en retenait qu'une comme meilleure, et ses réponses ne revenaient donc qu'à un seul client. Avec la variante 2 :

- sur PE1, AGRO et MEDC n'exportent que `65010:100` et `65010:200`, que SERVICES n'importe plus ;
- seul PE3 exporte les RT dédiés `65010:111` et `65010:211`, que SERVICES importe ;
- les plages de A2 et M2 sont distinctes (`10.1.2.0/24` et `10.1.3.0/24`) : chaque préfixe n'a plus qu'un seul chemin dans SERVICES, et le serveur sait répondre à chaque client.

**Le prix.** Les sites **A1 et M1 n'ont plus accès au serveur** : on a supprimé le conflit en excluant les sites dont les plages se chevauchent. La table de SERVICES contient toujours le serveur (`10.9.9.0/24`) ; ce qui a disparu, c'est `10.1.1.0/24`.

**Solutions pour servir tous les sites** :

| Solution | Principe | Limite |
|---|---|---|
| Adresses uniques côté service | Renuméroter les sites en conflit pour que les plages ne se chevauchent plus | Impossible si les clients gardent leur plan d'adressage privé |
| Traduction d'adresses (NAT) | Traduire les plages en conflit vers des adresses uniques avant leur entrée dans la VRF de service | Complexité et équipement supplémentaire |
| Une VRF de service par client | Chaque client a sa propre VRF de service, qui n'importe que le RT de ce client : il n'y a plus de chevauchement dans une même table | Le serveur doit être joignable depuis chaque VRF de service, ce qui multiplie les VRF et les raccordements |

### 2. Comparer avec les règles d'extranet de la diapositive 23 et avec la tâche 2 de la diapositive 38

La variante 1 reprend le **corrigé du support** (tâche 2) :

| Élément | Support (corrigé de la tâche 2) | Observé |
|---|---|---|
| RD et RT des clients | `65010:100` et `65010:200` | identiques |
| VRF du serveur | exporte `65010:999`, importe `65010:100` et `65010:200` | identique |
| VRF clientes | importent aussi `65010:999` | identique |
| Cas des plages qui se chevauchent (A1 et M1) | **non prévu** : le corrigé de la diapositive 43 ne traite pas ce cas | conflit observé dans SERVICES |

Le montage du support suffit donc pour les sites sans chevauchement (A2 et M2), mais il **ne prévoit pas** le chevauchement de `10.1.1.0/24`. La variante 2 est une **correction ajoutée** par rapport au support : les RT `65010:111` et `65010:211` n'y figurent pas.
`

### 3. Quel RT identifie le serveur ? Qui importe quoi ?

Le RT qui identifie le serveur est **`65010:999`**. C'est le RT d'**export** de la VRF SERVICES : les routes du serveur partent avec ce RT. Les VRF clientes l'**importent** pour apprendre le chemin vers `10.9.9.0/24`, et la VRF SERVICES importe en échange les RT des clients pour apprendre les routes de retour.

Matrice d'import et d'export, **variante 1** (support) :

| VRF | Exporte | Importe |
|---|---|---|
| AGRO (PE1, PE3) | 65010:100 | 65010:100, 65010:999 |
| MEDC (PE1, PE3) | 65010:200 | 65010:200, 65010:999 |
| SERVICES (PE2) | 65010:999 | 65010:100, 65010:200 |

Matrice d'import et d'export, **variante 2** (correction) :

| VRF | Exporte | Importe |
|---|---|---|
| AGRO sur PE1 | 65010:100 | 65010:100 |
| MEDC sur PE1 | 65010:200 | 65010:200 |
| AGRO sur PE3 | 65010:100, 65010:111 | 65010:100, 65010:999 |
| MEDC sur PE3 | 65010:200, 65010:211 | 65010:200, 65010:999 |
| SERVICES (PE2) | 65010:999 | 65010:111, 65010:211 |

Qui reçoit les routes de qui, **variante 2** (✓ : la VRF de la colonne importe les routes de la VRF de la ligne) :

| Exporte ↓ / Importe → | AGRO PE1 | MEDC PE1 | AGRO PE3 | MEDC PE3 | SERVICES |
|---|---|---|---|---|---|
| AGRO PE1 | n/a | – | ✓ | – | – |
| MEDC PE1 | – | n/a | – | ✓ | – |
| AGRO PE3 | ✓ | – | n/a | – | ✓ |
| MEDC PE3 | – | ✓ | – | n/a | ✓ |
| SERVICES | – | – | ✓ | ✓ | n/a |

Lecture : A1 et M1 (sur PE1) n'importent jamais le RT du serveur, donc n'atteignent pas le serveur. AgroCam et MedCentre ne s'importent jamais mutuellement : l'isolation est conservée.

## Limites et écarts avec le support

- **Conflit de l'extranet.** Le corrigé du support (variante 1) ne prévoit pas le cas où deux clients partagent une plage et accèdent à une VRF de service commune. Le conflit sur `10.1.1.0/24` est une **analyse** faite dans ce laboratoire, pas un fait du support.
- **Variante 2.** La correction (RT `65010:111` et `65010:211`) est un ajout : elle règle le conflit pour A2 et M2 mais exclut A1 et M1 du serveur.
- **Chemin de capture.** Entre PE3 et PE2, deux chemins de même coût existent (par P2 et par P3) : la capture du guide sur L4 peut rester vide pour A2 et M2.

## Contrôle

- [x] La session eBGP PE2—SRV est **Established**.
- [x] Variante 1 : A2 et M2 atteignent le serveur, A2 et M2 ne se voient pas.
- [x] Conflit constaté : deux chemins pour `10.1.1.0/24` dans SERVICES, un seul retenu.
- [x] Variante 2 : A2 et M2 atteignent le serveur, A1 et M1 non.
- [x] Variante 2 : A1 et M1 joignent toujours leurs propres sites, et restent isolés l'un de l'autre.
- [x] `show ip route vrf SERVICES` : plus de `10.1.1.0/24`.
- [x] Capture L4 (ou L6) : label VPN de SERVICES.
- [x] Matrice d'import et d'export rédigée.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Session PE2—SRV : `![summary](../docs/img/lab5/lab5-summary-services.png)`
- Pings de la variante 1 : `![variante 1](../docs/img/lab5/lab5-ping-variante1.png)`
- Constat du conflit, PE2 : `![conflit](../docs/img/lab5/lab5-conflit-pe2.png)`
- Table de SERVICES (variante 2) : `![services](../docs/img/lab5/lab5-route-services.png)`
- Pings de la variante 2 : `![variante 2](../docs/img/lab5/lab5-ping-variante2.png)`
- Capture sur L4 : `![capture L4](../docs/img/lab5/lab5-capture-L4.png)`

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| Le ping de CE-A2 vers `10.1.3.1` (le LAN de M2) **réussit**, alors qu'AgroCam et MedCentre doivent être isolés | `10.1.3.1/24` était aussi configurée sur `lo` de **CE-A2** (par exemple en collant le bloc de CE-M2 dans la mauvaise console). Un ping vers sa propre adresse réussit toujours, sans quitter le nœud : ce n'était pas une fuite du VPN. Les RT de PE3 étaient corrects et PE2 ne réexportait pas les routes clientes | `ip addr del 10.1.3.1/24 dev lo` sur CE-A2, et vérifier que `show running-config` ne contient aucune trace de la configuration de CE-M2 (`10.1.3`, `65202`, `192.168.22`). Le ping échoue alors comme attendu |
| `Can't open configuration file /etc/frr/vtysh.conf due to 'No such file or directory'` | `vtysh` cherche un fichier de réglages facultatif qui n'existe pas dans le nœud | Simple avertissement. `touch /etc/frr/vtysh.conf` le fait disparaître |

Leçon : un ping réussi ne prouve la connectivité que si on a vérifié que le test passe bien par le réseau (`ip -br addr`, `ip route get <destination>`, adresse source du ping, TTL et temps de réponse).

## Ce que j'ai appris

- Un **extranet** se construit avec les RT : la VRF du serveur exporte son propre RT, les VRF clientes l'importent, et les clients n'importent jamais les RT les uns des autres.
- Deux clients qui partagent une plage et accèdent à une **même** VRF de service créent un **conflit** : deux routes pour le même préfixe, un seul meilleur chemin, et des réponses qui ne reviennent qu'à un seul client.
- Corriger un tel conflit coûte quelque chose : exclure les sites en conflit (variante 2), ou ajouter du NAT, de la renumérotation ou une VRF de service par client.
- Un ping vers sa propre adresse réussit toujours : toujours vérifier l'adresse source et le chemin d'un test d'isolation.
- Entre deux PE, plusieurs chemins de même coût peuvent exister : une capture sur un seul lien peut rester vide.

## Suite

[Laboratoire 6 : passage à SR-MPLS](lab6.md)
