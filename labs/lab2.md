# Laboratoire 2 : GRE, OSPF dans le tunnel, puis IPsec

**Durée prévue :** 45 min · **Date :** `08/12/2026` · **Statut :** terminé

## Objectif

Comprendre pourquoi on ajoute **GRE** devant IPsec (diapositive 15) : GRE transporte le multicast d'OSPF, que le tunnel IPsec seul du [laboratoire 1](lab1.md) ne porte pas facilement.

Le laboratoire a trois temps :

1. Créer un tunnel GRE entre les deux passerelles et y faire passer OSPF, **sans chiffrement** (capture A : tout est lisible).
2. Protéger ce tunnel GRE avec IPsec en **mode transport**.
3. Constater que GRE disparaît de la capture et que seul de l'ESP est visible (capture B), alors qu'OSPF continue de fonctionner.

## Topologie

Même topologie que le laboratoire 1 (partie A du projet GNS3), avec un tunnel GRE ajouté entre les deux passerelles.

```
GW-HQ eth0 ───────── eth0 INET eth1 ───────── eth0 GW-BR
198.51.100.1/30      198.51.100.2/30  203.0.113.2/30      203.0.113.1/30
lo : 10.10.1.1/24                                         lo : 10.20.1.1/24

GW-HQ gre1 10.255.0.1/30 ═══ tunnel GRE ═══ gre1 10.255.0.2/30 GW-BR
```

| Nœud | Interface | Adresse | Rôle |
|---|---|---|---|
| GW-HQ | eth0 ; lo ; gre1 | 198.51.100.1/30 ; 10.10.1.1/24 ; 10.255.0.1/30 | Passerelle du siège |
| INET | eth0 ; eth1 | 198.51.100.2/30 ; 203.0.113.2/30 | Routeur qui joue Internet |
| GW-BR | eth0 ; lo ; gre1 | 203.0.113.1/30 ; 10.20.1.1/24 ; 10.255.0.2/30 | Passerelle de l'agence |

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| FRR | `8.4_git` |
| strongSwan | `5.9.5` |

## Étape 1 : arrêter le tunnel du laboratoire 1

Sur **GW-HQ** et **GW-BR** :

```bash
ipsec stop
ip xfrm policy flush
ip xfrm state flush
```

Si un nœud a été redémarré depuis le laboratoire 1, il faut d'abord refaire l'adressage de l'[étape 1 du laboratoire 1](lab1.md#étape-1--adresser-les-nœuds).

## Étape 2 : créer le tunnel GRE

Sur **GW-HQ** :

```bash
ip tunnel add gre1 mode gre local 198.51.100.1 remote 203.0.113.1 ttl 64
ip addr add 10.255.0.1/30 dev gre1
ip link set gre1 up mtu 1400
```

Sur **GW-BR** (local et remote échangés, adresse `10.255.0.2`) :

```bash
ip tunnel add gre1 mode gre local 203.0.113.1 remote 198.51.100.1 ttl 64
ip addr add 10.255.0.2/30 dev gre1
ip link set gre1 up mtu 1400
```

Test depuis GW-HQ :

```bash
ping -c 3 10.255.0.2
```

Le ping doit réussir. En cas d'échec de `ip tunnel add`, charger le module sur Ubuntu avec `sudo modprobe ip_gre`.

**Résultat obtenu :** 
```bash
bash-5.1# ping -c 3 10.255.0.2
PING 10.255.0.2 (10.255.0.2) 56(84) bytes of data.
64 bytes from 10.255.0.2: icmp_seq=1 ttl=64 time=0.706 ms
64 bytes from 10.255.0.2: icmp_seq=2 ttl=64 time=0.965 ms
64 bytes from 10.255.0.2: icmp_seq=3 ttl=64 time=0.915 ms

--- 10.255.0.2 ping statistics ---
3 packets transmitted, 3 received, 0% packet loss, time 2042ms
rtt min/avg/max/mdev = 0.706/0.862/0.965/0.112 ms
```

## Étape 3 : OSPF dans le tunnel

Sur **GW-HQ** :

```bash
cat > /tmp/ospf.conf <<'EOF'
router ospf
 ospf router-id 1.1.1.1
!
interface gre1
 ip ospf area 0
 ip ospf network point-to-point
!
interface lo
 ip ospf area 0
EOF
vtysh -f /tmp/ospf.conf
```

Sur **GW-BR** : même fichier, avec `ospf router-id 2.2.2.2`.

Vérifications sur chaque passerelle :

```bash
vtysh -c 'show ip ospf neighbor'
vtysh -c 'show ip route ospf'
ping -c 3 -I 10.10.1.1 10.20.1.1
```

Résultat attendu :

- Le voisin OSPF est en état **Full** (10 à 40 secondes).
- Le LAN distant apparaît comme une route `/32` (FRR annonce les loopbacks en /32).
- Le ping entre les deux LAN réussit, **sans IPsec**.

**Résultat obtenu :** 
```bash
Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
2.2.2.2           1 Full/-          24m33s            38.000s 10.255.0.2      gre1:10.255.0.1                      0     0     0
```

## Étape 4 : capture A (GRE seul)

1. Clic droit sur le lien **GW-HQ — INET**, puis **Start capture**.
2. Filtre d'affichage : `gre || ospf`. Attendre environ 30 secondes : OSPF envoie un Hello toutes les 10 secondes.
3. Déplier un paquet Hello.
4. Arrêter la capture (clic droit sur le lien, **Stop capture**) et l'enregistrer.

Empilement observé, de l'extérieur vers l'intérieur :

| Couche | Contenu |
|---|---|
| IP externe | 198.51.100.1 → 203.0.113.1 (protocole GRE) |
| GRE | En-tête de 4 octets |
| IP interne | 10.255.0.1 → **224.0.0.5** (adresse multicast des routeurs OSPF) |
| OSPF | Hello, entièrement lisible |

Capture enregistrée : [`lab2-A-gre.pcapng`](../captures/lab2-A-gre.pcapng)

## Étape 5 : protéger le GRE avec IPsec (mode transport)

Sans *traffic selector*, strongSwan protège **tout** le trafic entre les deux adresses publiques, GRE compris. On remplace la section `connections` du laboratoire 1 et on garde les mêmes secrets.

`GW-HQ:/etc/swanctl/swanctl.conf` :

```
connections {
  gre-ipsec {
    version = 2
    local_addrs = 198.51.100.1
    remote_addrs = 203.0.113.1
    proposals = aes256gcm16-prfsha256-ecp256
    local {
      auth = psk
      id = hq
    }
    remote {
      auth = psk
      id = br
    }
    children {
      gre {
        mode = transport
        esp_proposals = aes256gcm16-ecp256
        start_action = start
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
```

`GW-BR:/etc/swanctl/swanctl.conf` : même fichier, avec les adresses et identités échangées.

```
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
```

**Écart avec le guide :** comme au laboratoire 1, GW-BR utilise `start_action = none` : seule GW-HQ lance la négociation.

Différences avec le laboratoire 1 :

| | Laboratoire 1 | Laboratoire 2 |
|---|---|---|
| Mode | `tunnel` | `transport` |
| Trafic protégé | Les deux LAN (`local_ts` / `remote_ts`) | Tout le trafic entre les deux adresses publiques, GRE compris |

Démarrage : **lancer d'abord une nouvelle capture** sur le lien GW-HQ — INET, puis, sur **GW-BR** et ensuite sur **GW-HQ** :

```bash
ipsec start
swanctl --load-all
swanctl --list-sas
```

**Résultat obtenu :** `<coller ici la sortie de swanctl --list-sas>`

## Étape 6 : capture B (GRE sous IPsec)

Après environ 30 secondes, constater :

- Le filtre `gre` ne renvoie **plus rien**.
- Le filtre `esp` montre tout le trafic, avec ses SPI, au contenu illisible.
- `vtysh -c 'show ip ospf neighbor'` indique toujours **Full**, et le ping entre les LAN réussit.

En mode transport, le paquet GRE garde son en-tête IP externe : ESP s'insère entre cet en-tête et le paquet GRE, et chiffre tout le reste (GRE, IP interne, OSPF).

| Couche | Contenu |
|---|---|
| IP externe | 198.51.100.1 → 203.0.113.1 (protocole ESP) |
| ESP | SPI et numéro de séquence, en clair |
| GRE, IP interne, OSPF | **Chiffrés**, illisibles |

Capture enregistrée : [`lab2-B-gre-ipsec.pcapng`](../captures/lab2-B-gre-ipsec.pcapng)

## Questions du compte rendu

### 1. Pourquoi OSPF n'aurait-il pas pu passer directement dans le tunnel IPsec du laboratoire 1 ?

Trois raisons se combinent :

- **Le multicast n'est pas couvert par les *traffic selectors*.** Au laboratoire 1, le tunnel ne protège que le trafic entre `10.10.1.0/24` et `10.20.1.0/24`. Un Hello OSPF a pour destination `224.0.0.5` et pour source l'adresse de l'interface qui l'envoie : aucune des deux n'appartient à ces sous-réseaux, donc la politique IPsec ne s'applique pas à lui.
- **Il n'y a pas d'interface sur laquelle faire tourner OSPF.** Un tunnel IPsec en mode tunnel, tel que configuré ici, n'est pas une interface réseau : il agit sur les paquets qui correspondent à ses sélecteurs. OSPF doit être activé sur une interface, et il n'en existait aucune qui représente le lien entre les deux passerelles.
- **IPsec ne transporte pas facilement le multicast.** C'est ce que dit le guide (diapositive 15).

GRE résout le problème : il crée une interface virtuelle (`gre1`) sur laquelle on active OSPF, et il encapsule les paquets multicast dans des paquets **unicast** entre les deux adresses publiques. IPsec n'a plus qu'à protéger ce trafic unicast, en mode transport.

### 2. Combien d'octets de plus le GRE ajoute-t-il par paquet ? Justifier la MTU de 1400 et le MSS de 1360 (diapositive 50).

**Surcoût du GRE : 24 octets par paquet**, soit :

| Élément | Octets |
|---|---|
| Nouvel en-tête IP externe | 20 |
| En-tête GRE de base | 4 |
| **Total** | **24** |

Un paquet IP de 84 octets (ping de 56 octets de données) devient donc un paquet de **108 octets**, soit 122 octets de trame avec l'en-tête Ethernet de 14 octets. À vérifier sur la capture A : `106 octets`.

**MTU de 1400.** Le lien physique a une MTU de 1500. Les en-têtes ajoutés par GRE (24 octets) puis par ESP en mode transport (moins de 40 octets) doivent tenir dans l'écart entre 1500 et la MTU de `gre1`. Avec 1400, il reste une marge de 100 octets qui évite la fragmentation.

**MSS de 1360.** Le MSS est la taille maximale des données TCP d'un segment : MTU − 20 (en-tête IP) − 20 (en-tête TCP), soit **1400 − 40 = 1360**.

### 3. Pour 50 agences, combien de tunnels GRE faut-il en maillage complet ? Quel mécanisme DMVPN évite de les configurer ?

Pour *n* sites, un maillage complet demande *n*(*n* − 1) / 2 tunnels : 50 × 49 / 2 = **1 225 tunnels GRE**.

DMVPN évite de les configurer un par un grâce à **NHRP** (*Next Hop Resolution Protocol*) combiné à une interface GRE multipoint (**mGRE**) : chaque agence ne configure qu'un tunnel vers le site central (le *hub*), s'y enregistre via NHRP, et les tunnels directs entre agences (*spoke-to-spoke*) sont créés à la demande, quand du trafic le justifie (redirection NHRP de la phase 3, diapositives 16 et 17).

## Contrôle

- [x] `ping 10.255.0.2` réussit (tunnel GRE actif).
- [x] `show ip ospf neighbor` indique **Full**.
- [x] `show ip route ospf` montre le LAN distant en `/32`.
- [x] Le ping entre les deux LAN réussit, sans IPsec.
- [x] Capture A : un Hello OSPF vers 224.0.0.5, lisible dans GRE.
- [x] `swanctl --list-sas` montre une IKE_SA et une CHILD_SA en mode transport.
- [x] Capture B : le filtre `gre` ne renvoie rien, le filtre `esp` montre le trafic.
- [x] L'adjacence OSPF reste **Full** sous IPsec.
- [x] Les deux captures sont enregistrées.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Tunnel GRE actif : `![ping gre](../docs/img/lab2/lab2-ping-gre.png)`
- Voisin OSPF Full : `![ospf neighbor](../docs/img/lab2/lab2-ospf-neighbor.png)`
- Routes OSPF : `![ospf route](../docs/img/lab2/lab2-ospf-route.png)`
- Capture A, paquet Hello déplié : `![capture A](../docs/img/lab2/lab2-capture-a.png)`
- IKE_SA et CHILD_SA : `![list-sas](../docs/img/lab2/lab2-list-sas.png)`
- Capture B, filtre `esp` : `![capture B](../docs/img/lab2/lab2-capture-b.png)`
- OSPF toujours Full sous IPsec : `![ospf apres](../docs/img/lab2/lab2-ospf-apres-ipsec.png)`

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| `Can't open configuration file /etc/frr/vtysh.conf due to 'No such file or directory'` en lançant `vtysh -f /tmp/ospf.conf` | `vtysh` cherche un fichier de réglages facultatif qui n'existe pas dans le nœud | Simple avertissement, la configuration est appliquée (à vérifier avec `vtysh -c 'show running-config'`). `touch /etc/frr/vtysh.conf` le fait disparaître |

## Ce que j'ai appris

- OSPF a besoin d'une **interface** et utilise du **multicast** (224.0.0.5) : GRE fournit l'une et encapsule l'autre dans de l'unicast.
- GRE seul n'assure aucune confidentialité : en capture A, tout est lisible, Hello OSPF compris.
- IPsec en mode **transport** protège le paquet GRE sans ajouter de nouvel en-tête IP : la capture B ne montre plus que de l'ESP.
- GRE ajoute 24 octets par paquet, d'où la MTU de 1400 et le MSS de 1360.
- Un maillage complet de GRE ne passe pas à l'échelle (1 225 tunnels pour 50 sites) : DMVPN y répond avec NHRP.

## Suite

[Laboratoire 3 : cœur MPLS avec OSPF et LDP](lab3.md)
