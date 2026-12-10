# Laboratoire 4 : L3VPN pour AgroCam et MedCentre

**Durée prévue :** 75 min · **Date :** `09/12/2026` · **Statut :** terminé

## Objectif

Faire cohabiter deux clients qui ont **la même plage d'adresses** (`10.1.1.0/24`) sur le réseau de l'opérateur, et observer les **deux labels** présents sur le fil (diapositives 19 à 23) :

- chaque client est isolé dans sa propre **VRF**, avec son **RD** et son **RT** ;
- les PE échangent les routes des clients avec **MP-BGP (VPNv4)** ;
- les paquets traversent le cœur avec un label de transport (LDP) et un label VPN.

Le laboratoire utilise la **partie B** complète, sauf le serveur commun, qui arrive au [laboratoire 5](lab5.md). Il repose sur le cœur construit au [laboratoire 3](lab3.md).

## Topologie

Sites clients et raccordements :

| Site | CE (AS) | Raccordé à | Lien PE—CE | LAN du site (sur `lo` du CE) | VRF | RD et RT |
|---|---|---|---|---|---|---|
| A1 AgroCam | CE-A1 (65101) | PE1 eth2 | 192.168.11.0/30 (PE .1, CE .2) | 10.1.1.0/24, CE en .1 | AGRO | 65010:100 |
| M1 MedCentre | CE-M1 (65201) | PE1 eth3 | 192.168.12.0/30 (PE .1, CE .2) | 10.1.1.0/24, CE en .1 | MEDC | 65010:200 |
| A2 AgroCam | CE-A2 (65102) | PE3 eth2 | 192.168.21.0/30 (PE .1, CE .2) | 10.1.2.0/24, CE en .1 | AGRO | 65010:100 |
| M2 MedCentre | CE-M2 (65202) | PE3 eth3 | 192.168.22.0/30 (PE .1, CE .2) | 10.1.3.0/24, CE en .1 | MEDC | 65010:200 |

Les RD et RT reprennent le plan de la tâche 1 du support (`65010:100` pour AgroCam, `65010:200` pour MedCentre). Chaque site a un AS différent, pour que BGP n'ait pas à tolérer son propre numéro d'AS dans un chemin.

Les sites A1 et M1 ont la **même plage** `10.1.1.0/24` : c'est la démonstration de l'isolation par VRF. Les sites A2 et M2 ont des plages distinctes, ce qui servira à l'extranet du laboratoire 5.

| VRF Linux | Table | Présente sur |
|---|---|---|
| AGRO | 10 | PE1, PE3 |
| MEDC | 20 | PE1, PE3 |

PE2 ne reçoit que la session iBGP VPNv4 (sa VRF arrive au laboratoire 5).

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| FRR | 8.4 (`FRRouting 8.4_git`) |
| Nœuds démarrés | PE1, PE2, PE3, P1, P2, P3, CE-A1, CE-M1, CE-A2, CE-M2 (SRV éteint) |

## Étape 0 : remettre le cœur en état

Le laboratoire 4 s'appuie sur OSPF et LDP. Si les nœuds ont été redémarrés depuis le laboratoire 3, **chaque routeur du cœur** (y compris P1, P2 et P3) doit retrouver son réglage MPLS, ses interfaces et sa configuration (blocs de [`lab3-configs.md`](lab3-configs.md)). Vérification depuis PE1 :

```bash
vtysh -c 'show ip ospf neighbor'
vtysh -c 'show mpls ldp neighbor'
ping -c 2 -I 10.0.0.1 10.0.0.3
ping -c 2 -I 10.0.0.1 10.0.0.2
```

Tant que les voisins OSPF ne sont pas **Full**, que les voisins LDP ne sont pas **OPERATIONAL** et que les pings entre loopbacks échouent, il est inutile de tester le VPN.

## Étape 1 : VRF Linux sur PE1 et PE3

Sur **PE1** (eth2 pour AgroCam, eth3 pour MedCentre) :

```bash
ip link add AGRO type vrf table 10
ip link add MEDC type vrf table 20
ip link set AGRO up; ip link set MEDC up
ip link set eth2 master AGRO; ip link set eth3 master MEDC
ip link set eth2 up; ip link set eth3 up
sh /usr/local/bin/mpls-init.sh
```

PE3 : mêmes commandes. L'interface doit toujours être rattachée à la VRF **avant** de recevoir son adresse.

**Écart avec le guide :** `mpls-init.sh` est relancé après la création des VRF, pour activer aussi le MPLS en entrée sur les périphériques VRF, qui n'existaient pas au premier lancement.

## Étape 2 : configuration FRR des PE

Configuration de **PE1** (extrait : l'instance par défaut et la VRF AGRO ; la VRF MEDC est identique avec `eth3`, `192.168.12.x`, l'AS `65201` et `65010:200`) :

```bash
vtysh <<'EOF'
configure terminal
interface eth2 vrf AGRO
 ip address 192.168.11.1/30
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
end
write memory
EOF
```

Ce que fait chaque partie :

| Partie | Rôle |
|---|---|
| `router bgp 65010` + `address-family ipv4 vpn` | Sessions **iBGP VPNv4** entre les PE, via les loopbacks (`update-source lo`) |
| `router bgp 65010 vrf AGRO` | Instance BGP de la VRF : session eBGP avec le CE et paramètres VPN |
| `rd vpn export` | **RD** : rend unique le préfixe dans la table VPN |
| `rt vpn both` | **RT** d'export (attaché aux routes qui quittent la VRF) et d'import (filtre ce que la VRF accepte) |
| `label vpn export auto` | Alloue le **label VPN** annoncé aux autres PE |
| `export vpn` / `import vpn` | Active le passage des routes entre la VRF et la table VPN |

Configuration de **PE3** : même modèle, avec `router-id 10.0.0.3`, les voisins `10.0.0.1` et `10.0.0.2`, et les liens `192.168.21.x` (AS 65102) et `192.168.22.x` (AS 65202). **PE2** : la seule session iBGP VPNv4, avec les voisins `10.0.0.1` et `10.0.0.3`. Les blocs complets sont dans [`lab4-configs.md`](lab4-configs.md).

## Étape 3 : configuration des CE

Exemple pour **CE-A1** :

```bash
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

Les autres CE changent selon ce tableau :

| CE | `eth0` | LAN sur `lo` | AS du CE | Voisin PE |
|---|---|---|---|---|
| CE-A1 | 192.168.11.2/30 | 10.1.1.1/24 | 65101 | 192.168.11.1 |
| CE-M1 | 192.168.12.2/30 | 10.1.1.1/24 | 65201 | 192.168.12.1 |
| CE-A2 | 192.168.21.2/30 | 10.1.2.1/24 | 65102 | 192.168.21.1 |
| CE-M2 | 192.168.22.2/30 | 10.1.3.1/24 | 65202 | 192.168.22.1 |

**Écart avec le guide :** les configurations FRR sont saisies avec `vtysh <<'EOF'` (lignes exécutées une à une) plutôt qu'avec `vtysh -f`, qui avait refusé une partie des blocs imbriqués au laboratoire 3.

## Étape 4 : vérifications

Sur **PE1** :

```bash
vtysh -c 'show bgp ipv4 vpn summary'
vtysh -c 'show bgp ipv4 vpn'
vtysh -c 'show ip route vrf AGRO'
vtysh -c 'show ip route vrf MEDC'
```

Résultat attendu :

- Toutes les sessions BGP sont **Established** (les deux autres PE, et un CE par VRF).
- Dans la table VPN, `10.1.1.0/24` apparaît **deux fois**, sous les RD `65010:100` et `65010:200`, avec leur RT.
- Chaque VRF contient son propre `10.1.1.0/24`, vers son propre CE.


Tests de bout en bout :

| Depuis | Commande | Résultat attendu | Résultat obtenu |
|---|---|---|---|
| CE-A1 | `ping -c 3 -I 10.1.1.1 10.1.2.1` (site A2) | réussit | `100% reçu` |
| CE-A1 | `ping -c 3 -I 10.1.1.1 10.1.3.1` (site M2) | **échoue** | `100% perdu` |
| CE-M1 | `ping -c 3 -I 10.1.1.1 10.1.3.1` (site M2) | réussit | `100% reçu` |
| CE-M1 | `ping -c 3 -I 10.1.1.1 10.1.2.1` (site A2) | **échoue** | `100% perdu` |

L'isolation est démontrée si les pings « échoue » échouent bien alors que les deux clients utilisent la même plage `10.1.1.0/24`.

## Étape 5 : captures Wireshark

Capture sur **L2** (PE1 — P2) puis sur **L5** (P2 — PE3), filtre `mpls`, pendant un ping de CE-A1 vers CE-A2, puis de CE-M1 vers CE-M2.

| Capture | Fichier |
|---|---|
| L2 | [`lab4-L2.pcapng`](../captures/lab4-L2.pcapng) |
| L5 | [`lab4-L5.pcapng`](../captures/lab4-L5.pcapng) |

Observations attendues :

| Test | Lien | Labels sur les paquets PE1 → P2 puis P2 → PE3 |
|---|---|---|
| CE-A1 → CE-A2 | L2 | **2 labels** : celui du dessus est le label de transport (LDP) vers PE3, celui du dessous est le label VPN alloué par PE3 |
| CE-A1 → CE-A2 | L5 | **1 label** : le label VPN (P2 retire le label de transport, PHP) |
| CE-M1 → CE-M2 | L2 | Le **même** label de transport, un label VPN **différent** |



Mise à jour BGP (filtre `bgp.type == 2`, après `clear bgp *` sur PE3) : famille VPN (SAFI 128), RD, label, prochain saut `10.0.0.3` et communauté étendue **Route Target**.

## Questions du compte rendu

### 1. Pourquoi les deux 10.1.1.0/24 ne se confondent-ils pas ? Que contiennent exactement les routes VPNv4 ?

L'isolation se fait à deux niveaux :

- **Sur chaque PE**, chaque client a sa propre table de routage (VRF AGRO et VRF MEDC) : les deux `10.1.1.0/24` ne sont jamais dans la même table.
- **Entre les PE** (MP-BGP), le **RD** est placé devant le préfixe IPv4. `65010:100:10.1.1.0/24` et `65010:200:10.1.1.0/24` sont deux préfixes VPNv4 **différents** (8 octets de RD plus 4 octets d'IPv4), qui coexistent dans la table VPN sans se remplacer.

Une route VPNv4 contient :

- le **RD** et le préfixe IPv4 ;
- le **label VPN**, alloué par le PE qui a appris la route auprès du CE ;
- le **prochain saut**, c'est-à-dire la loopback de ce PE (`10.0.0.3` pour les sites A2 et M2) ;
- la communauté étendue **Route Target** (RT).


### 2. Que déduit-on des rôles du RD et du RT ?

Expérience : sur la VRF AGRO de PE1, `rt vpn import 65010:999` à la place de l'import d'origine :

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

Le ping de CE-A1 vers CE-A2 échoue, alors que le RD n'a pas changé. La configuration d'origine est ensuite rétablie avec `rt vpn both 65010:100`.

Déduction :

- Le **RD** ne fait que **distinguer** : il rend unique un préfixe dans la table VPN. Il ne décide pas qui reçoit la route.
- Le **RT** **distribue** : un RT d'**export** est attaché aux routes qui quittent une VRF, et une VRF n'**importe** que les routes dont le RT figure dans sa liste d'import. Avec l'import `65010:999`, la VRF AGRO de PE1 n'accepte plus les routes de A2 (qui portent `65010:100`) : elle n'a plus de route vers `10.1.2.0/24`, et le ping échoue.

Le problème réel rencontré dans ce laboratoire (voir « Problèmes rencontrés ») illustre la même idée : sans configuration du **RT d'export**, les routes d'un site partent sans Route Target, les autres PE ne les importent pas, et le VPN ne fonctionne pas, même avec des RD corrects.

### 3. Le contenu du ping est-il lisible dans la capture ? Qu'est-ce que cela dit du débat 2 ?

**Oui**, le contenu des paquets est lisible tel quel dans la capture : l'écho ICMP et les adresses `10.1.x.x` apparaissent en clair derrière les labels. Le MPLS **isole** (VRF, RD, RT, labels : un client ne voit pas le trafic d'un autre), mais il ne **chiffre** pas.

Pour le débat « faut-il chiffrer sur un MPLS d'opérateur ? », il n'y a pas de réponse unique, elle dépend de la confiance accordée à l'opérateur et de la sensibilité des données :

- **Arguments contre le chiffrement** : le cœur est maîtrisé par l'opérateur, le trafic est déjà isolé, et le chiffrement ajoute un surcoût et de la complexité.
- **Arguments pour** : toute personne qui a accès aux routeurs ou aux liens du cœur (personnel de l'opérateur, écoute, erreur de configuration) peut lire les données, et certaines données (par exemple celles de santé de MedCentre) peuvent exiger un chiffrement de bout en bout. Une solution est d'ajouter IPsec entre les sites (comme aux laboratoires 1 et 2) par-dessus le L3VPN.

## Contrôle

- [x] Cœur remis en état : OSPF **Full**, LDP **OPERATIONAL**, pings entre loopbacks réussis.
- [x] VRF AGRO et MEDC créées sur PE1 et PE3, interfaces rattachées.
- [x] Sessions iBGP VPNv4 **Established** entre PE1, PE2 et PE3.
- [x] Sessions PE—CE **Established** pour les quatre CE.
- [x] `show bgp ipv4 vpn` : `10.1.1.0/24` sous les deux RD, plus `10.1.2.0/24` et `10.1.3.0/24`.
- [x] Ping CE-A1 → CE-A2 réussit, CE-A1 → CE-M2 échoue.
- [x] Ping CE-M1 → CE-M2 réussit, CE-M1 → CE-A2 échoue.
- [x] Capture L2 : deux labels (transport et VPN).
- [x] Capture L5 : un seul label (VPN).
- [x] Label VPN différent entre AgroCam et MedCentre, label de transport identique.
- [x] Mise à jour BGP observée (RD, label, prochain saut, RT).
- [x] Expérience du RT d'import réalisée, configuration rétablie.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Sessions BGP VPN : `![bgp vpn summary](../docs/img/lab4/lab4-bgp-vpn-summary.png)`
- Table VPN de PE1 : `![bgp vpn](../docs/img/lab4/lab4-bgp-vpn.png)`
- Table de routage de la VRF AGRO : `![vrf agro](../docs/img/lab4/lab4-route-agro.png)`
- Table de routage de la VRF MEDC : `![vrf medc](../docs/img/lab4/lab4-route-medc.png)`
- Pings de bout en bout, AgroCam : `![ping agro](../docs/img/lab4/lab4-ping-agro.png)`
- Pings de bout en bout, MedCentre : `![ping medc](../docs/img/lab4/lab4-ping-medc.png)`
- Capture sur L2, deux labels : `![capture L2](../docs/img/lab4/lab4-capture-L2.png)`
- Capture sur L5, un label : `![capture L5](../docs/img/lab4/lab4-capture-L5.png)`
- Mise à jour BGP : `![bgp update](../docs/img/lab4/lab4-bgp-update.png)`

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| `Exiting: failed to connect to any daemons` en collant les commandes sur les CE ; `show bgp ipv4 vpn` répond « No BGP prefixes displayed, 0 exist » ; sessions PE—CE en `Connect` ; ping de PE1 vers le CE : `Destination Host Unreachable` | Les démons FRR ne tournaient pas sur ces nœuds : `vtysh` n'avait personne à qui parler, et rien de la configuration collée n'avait été appliqué. Aucune route de CE n'arrivait donc au PE | Démarrer FRR (`/usr/lib/frr/frrinit.sh start`), vérifier avec `vtysh -c 'show version'`, puis recoller le bloc du nœud |
| Sessions iBGP VPNv4 en `Active` ; pings de bout en bout en échec | Tous les nœuds avaient été redémarrés au début du laboratoire : **P1, P2 et P3 n'étaient plus configurés** (le réglage MPLS, l'état des interfaces et les VRF Linux ne survivent pas à un redémarrage). Les PE ne pouvaient donc ni se joindre ni échanger de labels | Remettre le cœur en état avec les blocs de `lab3-configs.md` et vérifier OSPF, LDP et les pings entre loopbacks (étape 0) |
| Le ping de CE-M1 vers CE-M2 échoue alors que celui de CE-A1 vers CE-A2 réussit | Configuration du **RT d'export** manquante (`<PE et VRF concernés>`) : les routes de M2 partaient sans Route Target et PE1 ne les importait pas dans la VRF MEDC | Rétablir `rt vpn both 65010:200` (ou `rt vpn export 65010:200`) dans la VRF MEDC, puis vérifier que `show bgp ipv4 vpn` affiche le RT sur `10.1.3.0/24` |
| `Can't open configuration file /etc/frr/vtysh.conf due to 'No such file or directory'` | `vtysh` cherche un fichier de réglages facultatif qui n'existe pas dans le nœud | Simple avertissement. `touch /etc/frr/vtysh.conf` le fait disparaître |

## Ce que j'ai appris

- Une **VRF** donne à chaque client sa propre table de routage : deux clients peuvent utiliser la même plage d'adresses sans conflit.
- Le **RD** distingue (il rend le préfixe VPNv4 unique), le **RT** distribue (il décide quelle VRF importe quelle route). Un RT d'export oublié suffit à couper un VPN.
- Les paquets d'un L3VPN portent **deux labels** : le label de transport (LDP) pour traverser le cœur, et le label VPN, qui désigne la VRF de destination sur le PE d'arrivée.
- Le label de transport est identique pour tous les clients (même destination PE3), alors que le label VPN est propre à chaque VRF.
- Le MPLS **isole mais ne chiffre pas** : le contenu des paquets est lisible dans le cœur.
- Le VPN repose sur le cœur : sans OSPF et LDP fonctionnels, les sessions iBGP entre PE ne s'établissent pas.
- Après un redémarrage des nœuds, il faut vérifier FRR, le réglage MPLS, les interfaces et les VRF avant de chercher une erreur de configuration.

## Suite

[Laboratoire 5 : extranet vers le serveur commun](lab5.md)
