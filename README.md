# INF4117 : simuler les VPN de RégioNet

Projet pratique du cours **INF4117, Séance 04 (VPN overlay et routage par segment)**.
Il reprend le cas RégioNet et le rend exécutable avec des outils libres : GNS3, Docker, FRRouting et strongSwan.

> Statut : en cours. Les laboratoires sont réalisés un par un ; la colonne « Statut » du tableau ci-dessous est mise à jour à chaque étape.

## Contexte

Le scénario se déroule en deux parties :

- **Partie A, une entreprise relie son siège et une agence à travers Internet.** On y observe IPsec, IKEv2 et GRE.
- **Partie B, l'opérateur RégioNet vend des VPN à deux clients**, AgroCam et MedCentre, qui utilisent la même plage d'adresses `10.1.1.0/24`. On y construit un L3VPN, un extranet vers un serveur commun, le routage par segment (SR-MPLS) et la protection rapide TI-LFA.

Chaque laboratoire se termine par une **preuve observable** : une commande ou une capture Wireshark.

## Objectifs

1. Expliquer IPsec et IKEv2 (laboratoires 1 et 2).
2. Concevoir un L3VPN avec VRF, RD et RT (laboratoires 3, 4 et 5).
3. Comparer DMVPN, L3VPN et EVPN-VPWS (voir [`docs/comparaison.md`](docs/comparaison.md)).
4. Expliquer SR-MPLS et TI-LFA (laboratoires 6 et 7).

## Outils

| Outil | Rôle |
|---|---|
| Ubuntu | Système hôte ; son noyau fournit le MPLS aux conteneurs |
| GNS3 | Dessiner la topologie, démarrer les nœuds, capturer sur n'importe quel lien |
| Docker | Un conteneur par nœud (routeur, client, serveur, passerelle) |
| FRRouting (FRR) | OSPF, LDP, BGP VPNv4, SR-MPLS, TI-LFA |
| strongSwan | IKEv2 et IPsec (ESP), piloté avec `swanctl` |
| Wireshark | Analyse des captures : IKE, ESP, GRE, OSPF, MPLS, BGP |

## Topologies

### Partie A : un tunnel entre deux passerelles

```mermaid
graph LR
  HQ["GW-HQ<br/>198.51.100.1<br/>LAN 10.10.1.0/24"] --- INET["INET<br/>(joue Internet)"]
  INET --- BR["GW-BR<br/>203.0.113.1<br/>LAN 10.20.1.0/24"]
```

### Partie B : le cœur RégioNet et ses clients

```mermaid
graph TD
  CEA1["CE-A1 AgroCam<br/>10.1.1.0/24"] --- PE1
  CEM1["CE-M1 MedCentre<br/>10.1.1.0/24"] --- PE1
  PE1 ---|"L1 : coût 10"| P1
  PE1 ---|"L2 : coût 10"| P2
  P1 ---|"L3 : coût 30"| P3
  P2 ---|"L4 : coût 10"| PE2
  P2 ---|"L5 : coût 10"| PE3
  P3 ---|"L6 : coût 10"| PE2
  P3 ---|"L7 : coût 10"| PE3
  PE2 --- SRV["SRV (serveur commun)<br/>10.9.9.0/24"]
  PE3 --- CEA2["CE-A2 AgroCam<br/>10.1.2.0/24"]
  PE3 --- CEM2["CE-M2 MedCentre<br/>10.1.3.0/24"]
```

Le chemin normal de PE1 vers PE3 passe par P2 (coût 20), comme l'exige MedCentre. Le lien PE1 — P2 (L2) est celui que TI-LFA doit protéger.

## Plan d'adressage (cœur)

Tous les routeurs du cœur appartiennent à l'AS 65010. Le SRGB est 16000 à 23999 : le label SR-MPLS d'un routeur est 16000 plus son index.

| Routeur | Loopback | Index SR | Label SR-MPLS |
|---|---|---|---|
| PE1 | 10.0.0.1/32 | 1 | 16001 |
| PE2 | 10.0.0.2/32 | 2 | 16002 |
| PE3 | 10.0.0.3/32 | 3 | 16003 |
| P1 | 10.0.0.11/32 | 11 | 16011 |
| P2 | 10.0.0.12/32 | 12 | 16012 |
| P3 | 10.0.0.13/32 | 13 | 16013 |

## Clients et serveur

| Site | Client | CE (AS) | Raccordé à | LAN | VRF | RD | RT |
|---|---|---|---|---|---|---|---|
| A1 | AgroCam | CE-A1 (65101) | PE1 | 10.1.1.0/24 | AGRO | 65010:100 | 65010:100 |
| M1 | MedCentre | CE-M1 (65201) | PE1 | 10.1.1.0/24 | MEDC | 65010:200 | 65010:200 |
| A2 | AgroCam | CE-A2 (65102) | PE3 | 10.1.2.0/24 | AGRO | 65010:100 | 65010:100 |
| M2 | MedCentre | CE-M2 (65202) | PE3 | 10.1.3.0/24 | MEDC | 65010:200 | 65010:200 |
| Serveur | SRV (65900) | : | PE2 | 10.9.9.0/24 | SERVICES | 65010:999 | export 65010:999 |

Les sites A1 et M1 ont **la même plage** : c'est la démonstration de l'isolation par VRF.

## Les laboratoires

| Labo | Titre | Durée | Preuve attendue | Statut |
|---|---|---|---|---|
| 0 | [Préparer la plateforme](labs/lab0.md) | 60 min | Nœuds démarrés, MPLS actif dans le noyau | Terminé |
| 1 | [Tunnel IPsec avec IKEv2](labs/lab1.md) | 45 min | 4 messages IKE puis des paquets ESP illisibles | Terminé |
| 2 | [GRE, OSPF dans le tunnel, puis IPsec](labs/lab2.md) | 45 min | OSPF visible dans GRE, puis seulement ESP | Terminé |
| 3 | [Cœur MPLS : OSPF et LDP](labs/lab3.md) | 45 min | Labels de transport dans la LFIB | Terminé |
| 4 | [L3VPN AgroCam et MedCentre](labs/lab4.md) | 75 min | Plages identiques isolées ; deux labels sur le fil | Terminé |
| 5 | [Extranet vers le serveur commun](labs/lab5.md) | 45 min | Accès au serveur sans fuite entre clients | Terminé |
| 6 | [Passage à SR-MPLS](labs/lab6.md) | 60 min | Labels 16001, 16002, 16003... à la place de LDP | Terminé |
| 7 | [Panne de lien et TI-LFA](labs/lab7.md) | 45 min | Pile de réparation ; pertes mesurées avec et sans TI-LFA | Terminé |

Les laboratoires 3 à 7 forment une chaîne : chacun repart de la configuration du précédent.

## Structure du dépôt

```
.
├── README.md
├── docker/              Dockerfile et mpls-init.sh
├── configs/             frr.conf et swanctl.conf de chaque nœud, par labo
├── captures/            captures Wireshark (.pcapng)
├── labs/                un compte rendu par laboratoire
└── docs/
    ├── img/             captures d'écran annotées
    ├── limites.md       limites et écarts avec le support
    ├── comparaison.md   DMVPN, L3VPN, EVPN-VPWS
    └── usage-ia.md      déclaration d'usage d'outils d'IA
```

## Reproduire le projet

Prérequis :

- Ubuntu avec GNS3 (gns3-gui et gns3-server), Docker et Wireshark installés.
- Modules noyau MPLS chargés : `sudo modprobe mpls_router mpls_gso mpls_iptunnel`.
- Un accès Internet au départ, pour télécharger l'image `frrouting/frr` et ses paquets.

Démarrage rapide :

```bash
git clone <URL-du-dépôt>
cd <nom-du-dépôt>/docker
docker build -t inf4117-lab .
```

Ensuite, suivez [`labs/lab0.md`](labs/lab0.md) pour créer le modèle GNS3, puis les laboratoires dans l'ordre.

## Limites et écarts avec le support

- La maquette est réduite : 3 PE et 3 P au lieu de 4 PE et 3 P, et quatre sites clients et un serveur au lieu de sept sites.
- Les routeurs sont des FRRouting au lieu d'IOS-XE : la syntaxe change, pas les concepts.
- SR-MPLS et TI-LFA sont marqués **expérimentaux** dans FRR.
- Le détail, avec les résultats réellement observés, est dans [`docs/limites.md`](docs/limites.md).

## Usage d'outils d'IA

Un assistant IA a été utilisé pour s'aider à comprendre le sujet et pour préparer des configurations. Chaque configuration proposée est vérifiée dans le laboratoire, et la preuve de vérification est notée dans [`docs/usage-ia.md`](docs/usage-ia.md).

## Sources

- Support de cours : « INF4117 Séance 04 : VPN overlay et routage par segment », Pr. Aminou Halidou, ENSPY. Le support n'est pas redistribué dans ce dépôt.
- Guide du cas pratique « Simuler les VPN de RégioNet » (3 décembre 2026).
- Documentation de FRRouting : [docs.frrouting.org](https://docs.frrouting.org).
- Documentation de strongSwan : [docs.strongswan.org](https://docs.strongswan.org).

## Auteur

`DJOUNKAM PANDONG Geraud Bryand`, `Master 1 Recherche, ENSPY`
