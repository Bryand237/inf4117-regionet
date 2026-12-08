# Laboratoire 1 : tunnel IPsec avec IKEv2

**Durée prévue :** 45 min · **Date :** `08/12/2026` · **Statut :** terminé

## Objectif

Observer la négociation **IKEv2** (`IKE_SA_INIT` puis `IKE_AUTH`) et le trafic **ESP** entre deux passerelles, comme aux diapositives 11 à 13.

Le scénario : le siège (`GW-HQ`) et une agence (`GW-BR`) ont chacun un LAN privé, et ils sont reliés par un réseau qu'ils ne contrôlent pas (`INET`). Internet ne route pas les adresses privées : sans tunnel, les deux LAN ne peuvent pas se parler. On construit donc un tunnel IPsec en **mode tunnel** entre les deux passerelles et on observe ce qui circule sur le lien.

## Topologie

Partie A du projet GNS3 (3 nœuds). Les LAN privés sont portés par l'interface `lo` de chaque passerelle, ce qui évite d'ajouter des machines.

```
GW-HQ eth0 ───────── eth0 INET eth1 ───────── eth0 GW-BR
198.51.100.1/30      198.51.100.2/30  203.0.113.2/30      203.0.113.1/30
lo : 10.10.1.1/24                                         lo : 10.20.1.1/24
```

| Nœud | Rôle | Interface | Adresse |
|---|---|---|---|
| GW-HQ | Passerelle du siège | eth0 ; lo | 198.51.100.1/30 ; 10.10.1.1/24 (LAN du siège) |
| INET | Routeur qui joue Internet | eth0 ; eth1 | 198.51.100.2/30 ; 203.0.113.2/30 |
| GW-BR | Passerelle de l'agence | eth0 ; lo | 203.0.113.1/30 ; 10.20.1.1/24 (LAN de l'agence) |

Les plages 198.51.100.0/24 et 203.0.113.0/24 sont réservées à la documentation (RFC 5737) : elles font ici office d'adresses publiques sans risque de conflit.

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| strongSwan | `5.9.5` |
| Wireshark | `4.2.2` |

## Étape 1 : adresser les nœuds

Sur **GW-HQ** :

```bash
ip link set eth0 up
ip addr add 198.51.100.1/30 dev eth0
ip addr add 10.10.1.1/24 dev lo
ip route add default via 198.51.100.2
```

Sur **GW-BR** :

```bash
ip link set eth0 up
ip addr add 203.0.113.1/30 dev eth0
ip addr add 10.20.1.1/24 dev lo
ip route add default via 203.0.113.2
```

Sur **INET** (il route entre ses deux interfaces mais ne connaît aucun LAN privé) :

```bash
ip link set eth0 up; ip link set eth1 up
ip addr add 198.51.100.2/30 dev eth0
ip addr add 203.0.113.2/30 dev eth1
sysctl -w net.ipv4.ip_forward=1
```

Ces commandes sont **perdues si un nœud redémarre** : il faut les retaper.

## Étape 2 : constater le problème avant le tunnel

Sur GW-HQ :

```bash
ping -c 5 203.0.113.1
ping -c 5 -I 10.10.1.1 10.20.1.1
```

Résultat attendu :

- Le premier ping **réussit** : les adresses publiques sont routées.
- Le second **échoue** : INET ne route pas les adresses privées.

**Résultat obtenu :** 
```bash
PING 203.0.113.1 (203.0.113.1) 56(84) bytes of data.
64 bytes from 203.0.113.1: icmp_seq=1 ttl=63 time=1.30 ms
64 bytes from 203.0.113.1: icmp_seq=2 ttl=63 time=0.933 ms
64 bytes from 203.0.113.1: icmp_seq=3 ttl=63 time=1.01 ms
64 bytes from 203.0.113.1: icmp_seq=4 ttl=63 time=0.917 ms
64 bytes from 203.0.113.1: icmp_seq=5 ttl=63 time=0.985 ms

--- 203.0.113.1 ping statistics ---
5 packets transmitted, 5 received, 0% packet loss, time 4006ms
rtt min/avg/max/mdev = 0.917/1.029/1.302/0.140 ms
bash-5.1# ping -c 5 -I 10.10.1.1 10.20.1.1
PING 10.20.1.1 (10.20.1.1) from 10.10.1.1 : 56(84) bytes of data.

```
```bash
PING 10.20.1.1 (10.20.1.1) from 10.10.1.1 : 56(84) bytes of data.

--- 10.20.1.1 ping statistics ---
5 packets transmitted, 0 received, 100% packet loss, time 4095ms

```

## Étape 3 : démarrer la capture Wireshark

1. Dans GNS3, clic droit sur le lien **GW-HQ — INET**, puis **Start capture**.
2. Laisser Wireshark ouvert **avant** de lancer strongSwan, sinon la négociation IKE n'est pas capturée.

## Étape 4 : configurer strongSwan

Le fichier est `/etc/swanctl/swanctl.conf` sur chaque passerelle (le dossier `/etc/swanctl` est un volume persistant du modèle GNS3).

`GW-HQ:/etc/swanctl/swanctl.conf` :

```
connections {
  hq-br {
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
      lan {
        local_ts = 10.10.1.0/24
        remote_ts = 10.20.1.0/24
        esp_proposals = aes256gcm16-ecp256
        mode = tunnel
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

`GW-BR:/etc/swanctl/swanctl.conf` : même fichier, avec les adresses, les identités et les sous-réseaux échangés.

```
connections {
  hq-br {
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
      lan {
        local_ts = 10.20.1.0/24
        remote_ts = 10.10.1.0/24
        esp_proposals = aes256gcm16-ecp256
        mode = tunnel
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

**Écart avec le guide :** le guide met `start_action = start` des deux côtés. Ici GW-BR utilise `none` : seule GW-HQ lance la négociation, ce qui évite deux négociations simultanées et donne exactement 4 messages IKE dans la capture.

Ce que fait chaque ligne :

| Ligne | Rôle |
|---|---|
| `version = 2` | Utiliser IKEv2. |
| `proposals = aes256gcm16-prfsha256-ecp256` | Algorithmes proposés pour l'IKE_SA : chiffrement AES-256-GCM, fonction pseudo-aléatoire SHA-256, Diffie-Hellman sur courbe elliptique 256 bits (groupe 19). |
| `auth = psk` et `id` | Authentification par clé partagée, avec l'identité de chaque côté (`hq`, `br`). |
| `local_ts` / `remote_ts` | *Traffic selectors* : les sous-réseaux protégés par le tunnel. |
| `esp_proposals = aes256gcm16-ecp256` | Algorithmes proposés pour la CHILD_SA (le trafic ESP). |
| `mode = tunnel` | Le paquet d'origine est entièrement encapsulé (diapositive 11). |
| `start_action` | Qui déclenche la négociation au chargement de la configuration. |
| `secrets` | La clé partagée, associée aux deux identités. |

## Étape 5 : démarrer strongSwan et tester

D'abord sur **GW-BR**, puis sur **GW-HQ** (capture déjà lancée) :

```bash
ipsec start
swanctl --load-all
```

Puis sur **GW-HQ** :

```bash
swanctl --list-sas
ip xfrm state
ping -c 5 -I 10.10.1.1 10.20.1.1
```

Résultat attendu :

- `swanctl --list-sas` montre une **IKE_SA** établie et une **CHILD_SA** avec ses SPI.
- `ip xfrm state` liste **deux SA ESP**, une par direction.
- Le ping, qui échouait à l'étape 2, **réussit** maintenant.

**Résultat obtenu :** 
```bash
bash-5.1# swanctl --list-sas
hq-br: #1, ESTABLISHED, IKEv2, 2b5dbb3752912339_i* 6d160e125210832f_r
  local  'hq' @ 198.51.100.1[4500]
  remote 'br' @ 203.0.113.1[4500]
  AES_GCM_16-256/PRF_HMAC_SHA2_256/ECP_256
  established 64s ago, rekeying in 13245s
  lan: #1, reqid 1, INSTALLED, TUNNEL, ESP:AES_GCM_16-256
    installed 64s ago, rekeying in 3269s, expires in 3896s
    in  c401a18d,      0 bytes,     0 packets
    out cb7349b0,      0 bytes,     0 packets
    local  10.10.1.0/24
    remote 10.20.1.0/24
bash-5.1# 
```
```bash
bash-5.1# ip xfrm state
src 198.51.100.1 dst 203.0.113.1
	proto esp spi 0xcb7349b0 reqid 1 mode tunnel
	replay-window 0 flag af-unspec
	aead rfc4106(gcm(aes)) 0xc1772ea32a4b630405115d9f112079696d76f0b7cd1f8dacc12ea0cb7fa8034d2595615b 128
	anti-replay context: seq 0x0, oseq 0x0, bitmap 0x00000000
src 203.0.113.1 dst 198.51.100.1
	proto esp spi 0xc401a18d reqid 1 mode tunnel
	replay-window 32 flag af-unspec
	aead rfc4106(gcm(aes)) 0x0990c4350598dfbbc4193b3de7346fa1b980280bd5b8253eab7cab8a80eb28e6f2123256 128
	anti-replay context: seq 0x0, oseq 0x0, bitmap 0x00000000
bash-5.1# 

```
```bash
bash-5.1# ping -c 5 -I 10.10.1.1 10.20.1.1
PING 10.20.1.1 (10.20.1.1) from 10.10.1.1 : 56(84) bytes of data.
64 bytes from 10.20.1.1: icmp_seq=1 ttl=64 time=0.794 ms
64 bytes from 10.20.1.1: icmp_seq=2 ttl=64 time=1.02 ms
64 bytes from 10.20.1.1: icmp_seq=3 ttl=64 time=1.16 ms
64 bytes from 10.20.1.1: icmp_seq=4 ttl=64 time=1.02 ms
64 bytes from 10.20.1.1: icmp_seq=5 ttl=64 time=3.14 ms

--- 10.20.1.1 ping statistics ---
5 packets transmitted, 5 received, 0% packet loss, time 4069ms
rtt min/avg/max/mdev = 0.794/1.426/3.138/0.863 ms

```

## Étape 6 : analyser la capture

Dans Wireshark, filtre d'affichage : `isakmp || esp` (Wireshark appelle ISAKMP le protocole d'IKE).

**Négociation IKE** : 4 messages sur UDP 500.

| # | Message | Type d'échange | Contenu lisible ? |
|---|---|---|---|
| 1 | `IKE_SA_INIT` (demande de GW-HQ) | 34 | Oui : algorithmes proposés, groupe Diffie-Hellman 19 |
| 2 | `IKE_SA_INIT` (réponse de GW-BR) | 34 | Oui : algorithme retenu |
| 3 | `IKE_AUTH` (demande) | 35 | Non : chiffré |
| 4 | `IKE_AUTH` (réponse) | 35 | Non : chiffré |

**Trafic ESP** : après la négociation, chaque ping apparaît comme un paquet ESP avec son **SPI**. Le contenu est illisible (chiffré).

Capture enregistrée : [`lab1-GWHQ-INET.pcapng`](../captures/lab1-GWHQ-INET.pcapng)

## Questions du compte rendu

### 1. Quelles adresses voit-on dans l'en-tête IP des paquets ESP ? Pourquoi 10.10.1.1 n'apparaît-il nulle part ?

Dans l'en-tête IP des paquets ESP, on ne voit que les **adresses publiques** des passerelles : `198.51.100.1` (GW-HQ) et `203.0.113.1` (GW-BR).

`10.10.1.1` n'apparaît nulle part parce que, **en mode tunnel**, le paquet d'origine (`10.10.1.1 → 10.20.1.1`) est **entièrement chiffré** et placé dans la charge utile ESP. GW-HQ ajoute ensuite un **nouvel en-tête IP** qui porte ses propres adresses publiques. INET route uniquement d'après cet en-tête externe : il n'a pas besoin de connaître les LAN privés, et il ne peut pas les lire.

L'interface `lo` de GW-HQ intervient bien : c'est elle qui est la source du ping (`-I 10.10.1.1`). Son adresse est simplement cachée dans le contenu chiffré.

### 2. Quelle taille a un paquet ESP par rapport au ping d'origine ?

- Un ping de **56 octets de données** donne un paquet IP d'origine de **84 octets** (20 d'en-tête IP + 8 d'en-tête ICMP + 56 de données).
- Wireshark affiche **154 octets** pour un paquet ESP. Cette valeur est la longueur de la **trame**, qui inclut les 14 octets de l'en-tête Ethernet. Le paquet IP encapsulé fait donc **154 − 14 = 140 octets**, ce qui correspond à l'ordre de grandeur annoncé par le guide (environ 140).

Décomposition du paquet ESP (AES-256-GCM avec ICV de 16 octets) :

| Élément | Octets |
|---|---|
| Nouvel en-tête IP (adresses publiques) | 20 |
| En-tête ESP (SPI + numéro de séquence) | 8 |
| Vecteur d'initialisation (IV) AES-GCM | 8 |
| Paquet d'origine chiffré (IP 20 + ICMP 8 + données 56) | 84 |
| Bourrage (2) + longueur du bourrage (1) + en-tête suivant (1) | 4 |
| ICV, étiquette d'authentification GCM | 16 |
| **Total du paquet IP** | **140** |
| En-tête Ethernet | 14 |
| **Longueur affichée par Wireshark** | **154** |

Le surcoût de l'ESP en mode tunnel est de **140 − 84 = 56 octets par paquet**. Ce calcul retombe exactement sur la mesure.

Comparaison avec le calcul de la diapositive 50 : `Il est dit sur la diapositive que l'authentification est recommande par certificat.`

### 3. La clé partagée est-elle conforme à la diapositive 13 ? Quelle alternative recommande le support ?

**Non.** Les passerelles s'authentifient avec une **clé partagée** (`auth = psk`, secret `Cle-TP-Seance04`). D'après le guide du TP, la diapositive 13 recommande plutôt des **certificats** dans `IKE_AUTH`. La clé partagée convient pour un laboratoire parce qu'elle est simple à mettre en place, mais elle doit être distribuée et gardée secrète des deux côtés, et elle est faible si elle est devinable.

AES-GCM est bien utilisé dans ce tunnel, mais c'est l'algorithme de **chiffrement** (lignes `proposals` et `esp_proposals`), pas la méthode d'**authentification** des passerelles, qui est la clé partagée.

Vérification : `<relire la formulation exacte de la diapositive 13>`

## Contrôle

- [x] Avant le tunnel : `ping 203.0.113.1` réussit et `ping -I 10.10.1.1 10.20.1.1` échoue.
- [x] `swanctl --list-sas` montre une IKE_SA et une CHILD_SA.
- [x] `ip xfrm state` liste deux SA ESP.
- [x] Après le tunnel : `ping -I 10.10.1.1 10.20.1.1` réussit.
- [x] La capture montre 4 messages IKE (types 34 et 35), puis des paquets ESP.
- [x] La capture est enregistrée sous `lab1-GWHQ-INET.pcapng`.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Ping avant le tunnel : `![ping avant](../docs/img/lab1/lab1-ping-avant.png)`
- IKE_SA et CHILD_SA : `![list-sas](../docs/img/lab1/lab1-list-sas.png)`
- SA ESP du noyau : `![xfrm](../docs/img/lab1/lab1-xfrm-state.png)`
- Ping après le tunnel : `![ping après](../docs/img/lab1/lab1-ping-apres.png)`
- Les 4 messages IKE dans Wireshark : `![ike](../docs/img/lab1/lab1-wireshark-ike.png)`
- Un paquet ESP déplié dans Wireshark : `![esp](../docs/img/lab1/lab1-wireshark-esp.png)`

## Expériences facultatives

- [ ] **Mauvaise clé partagée** : changer le secret d'un seul côté. `IKE_AUTH` doit échouer, sans tunnel et sans ESP.
- [ ] **NAT-T** : placer un routeur NAT entre les passerelles et observer le passage de UDP 500 à UDP 4500.
- [ ] **Suite obsolète** (3des, md5, groupe 2) : noter si strongSwan l'accepte.

## Problèmes rencontrés et solutions

Aucun problème rencontré.

## Ce que j'ai appris

- En mode tunnel, IPsec chiffre le paquet d'origine en entier, **en-tête IP compris** : les adresses privées ne sont jamais visibles sur le lien.
- La négociation IKE se fait en deux temps : `IKE_SA_INIT` (algorithmes, Diffie-Hellman, en clair) puis `IKE_AUTH` (authentification, chiffrée).
- L'ESP ajoute un surcoût fixe par paquet (ici 56 octets), à prévoir dans la MTU.
- Une clé partagée suffit pour un TP, mais les certificats sont recommandés.

## Suite

[Laboratoire 2 : GRE, OSPF dans le tunnel, puis IPsec](lab2.md)
