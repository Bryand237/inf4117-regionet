# Laboratoire 6 : passage à SR-MPLS

**Durée prévue :** 60 min · **Date :** `10/12/2026` · **Statut :** terminé

## Objectif

Remplacer **LDP** par le **routage par segment** (SR-MPLS) dans le cœur, et observer que le label d'un routeur est **le même partout** (diapositives 27 et 28) :

- OSPF annonce lui-même les labels (Prefix-SID), donc LDP n'est plus nécessaire ;
- le label d'un routeur vaut **16000 + son index** (SRGB `16000 - 23999`) ;
- le VPN des laboratoires 4 et 5 doit continuer à fonctionner sur ce nouveau transport.

Le laboratoire utilise la **partie B** complète, avec les laboratoires [4](lab4.md) et [5](lab5.md) en place.

## Plan SR

Le SRGB est le même sur tous les routeurs du cœur : `16000 - 23999`.

| Routeur | Loopback | Index | Label |
|---|---|---|---|
| PE1 | 10.0.0.1/32 | 1 | 16001 |
| PE2 | 10.0.0.2/32 | 2 | 16002 |
| PE3 | 10.0.0.3/32 | 3 | 16003 |
| P1 | 10.0.0.11/32 | 11 | 16011 |
| P2 | 10.0.0.12/32 | 12 | 16012 |
| P3 | 10.0.0.13/32 | 13 | 16013 |

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| FRR | 8.4 (`FRRouting 8.4_git`) |
| Nœuds démarrés | les 6 routeurs du cœur, les 4 CE et SRV |

SR-MPLS est **expérimental** dans FRR, et la version 8.4 est plus ancienne que la documentation citée par le guide.

Toutes les commandes du laboratoire sont dans [`lab6-configs.md`](lab6-configs.md).

## Étape 0 : état de départ avec LDP

1. Le VPN fonctionne avec LDP (un ping de CE-A1 vers CE-A2 réussit).
2. FRR tourne sur chacun des six routeurs du cœur.
3. Les piles de labels observées avec LDP (laboratoires 3 et 4) sont notées, car elles servent à la comparaison ci-dessous.

## Étape 1 : supprimer LDP et activer SR

Sur chacun des six routeurs, `no mpls ldp` puis la configuration SR dans OSPF. Exemple pour **PE1** :

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.1
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.1
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.1/32 index 1
exit
end
write memory
EOF
```

Les cinq autres routeurs changent le `router-id`, l'adresse du préfixe et l'index selon le tableau du plan SR (blocs complets dans `lab6-configs.md`).

| Ligne | Rôle |
|---|---|
| `no mpls ldp` | Supprime LDP : OSPF devient le seul protocole de distribution des labels de transport |
| `capability opaque`, `mpls-te on`, `router-info area` | Activent les LSA opaques qui transportent les informations SR |
| `segment-routing global-block 16000 23999` | Définit le SRGB, identique partout |
| `segment-routing prefix <loopback>/32 index <n>` | Annonce le Prefix-SID du routeur : label = base du SRGB + index |

## Étape 2 : vérifications

Sur chaque routeur (au moins PE1, P2 et PE3) :

```bash
vtysh -c 'show ip ospf neighbor'
vtysh -c 'show ip ospf database segment-routing'
vtysh -c 'show mpls table'
ip -M route
```

Sur **PE1** : `vtysh -c 'show ip route 10.0.0.3'`.

Résultat attendu :

- les voisins OSPF sont **Full** ;
- la base SR liste les **six routeurs** avec leur SRGB `16000 - 23999` et leur index ;
- la table des labels du noyau contient les labels **16001 à 16013** ;
- la route de PE1 vers `10.0.0.3` passe par P2 avec le **label 16003** ;
- le ping de CE-A1 vers CE-A2 refonctionne.

**Résultat obtenu :** 

**PE1**
```bash
Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
10.0.0.11         1 Full/-          5m56s             33.397s 172.16.1.2      eth0:172.16.1.1                      0     0     0
10.0.0.12         1 Full/-          5m50s             31.006s 172.16.2.2      eth1:172.16.2.1                      0     0     0

		OSPF Segment Routing database for ID 10.0.0.1

SR-Node: 10.0.0.1	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.1/32         SR Pfx (idx 1)                no-op.         lo          0.0.0.0
     172.16.1.1/32    SR Adj. (lbl 15011)            Pop(15011)       eth0       172.16.1.2
     172.16.1.1/32    SR Adj. (lbl 15010)            Pop(15010)       eth0       172.16.1.2
     172.16.2.1/32    SR Adj. (lbl 15015)            Pop(15015)       eth1       172.16.2.2
     172.16.2.1/32    SR Adj. (lbl 15014)            Pop(15014)       eth1       172.16.2.2

SR-Node: 10.0.0.12	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.12/32        SR Pfx (idx 12)            Pop(16012)       eth1       172.16.2.2
     172.16.2.2/32    SR Adj. (lbl 15009)                no-op.          -       172.16.2.1
     172.16.2.2/32    SR Adj. (lbl 15008)                no-op.          -       172.16.2.1
     172.16.4.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.4.2
     172.16.4.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.4.2
     172.16.5.1/32    SR Adj. (lbl 15007)                no-op.          -       172.16.5.2
     172.16.5.1/32    SR Adj. (lbl 15006)                no-op.          -       172.16.5.2

SR-Node: 10.0.0.13	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.13/32        SR Pfx (idx 13)    Swap(16013, 16013)       eth0       172.16.1.2
     172.16.3.2/32    SR Adj. (lbl 15007)                no-op.          -       172.16.3.1
     172.16.3.2/32    SR Adj. (lbl 15006)                no-op.          -       172.16.3.1
     172.16.6.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.6.2
     172.16.6.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.6.2
     172.16.7.1/32    SR Adj. (lbl 15009)                no-op.          -       172.16.7.2
     172.16.7.1/32    SR Adj. (lbl 15008)                no-op.          -       172.16.7.2

SR-Node: 10.0.0.11	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.11/32        SR Pfx (idx 11)            Pop(16011)       eth0       172.16.1.2
     172.16.1.2/32    SR Adj. (lbl 15005)                no-op.          -       172.16.1.1
     172.16.1.2/32    SR Adj. (lbl 15004)                no-op.          -       172.16.1.1
     172.16.3.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.3.2
     172.16.3.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.3.2

SR-Node: 10.0.0.3	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.3/32         SR Pfx (idx 3)    Swap(16003, 16003)       eth1       172.16.2.2
     172.16.5.2/32    SR Adj. (lbl 15011)                no-op.          -       172.16.5.1
     172.16.5.2/32    SR Adj. (lbl 15010)                no-op.          -       172.16.5.1
     172.16.7.2/32    SR Adj. (lbl 15015)                no-op.          -       172.16.7.1
     172.16.7.2/32    SR Adj. (lbl 15014)                no-op.          -       172.16.7.1

SR-Node: 10.0.0.2	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.2/32         SR Pfx (idx 2)    Swap(16002, 16002)       eth1       172.16.2.2
     172.16.4.2/32    SR Adj. (lbl 15011)                no-op.          -       172.16.4.1
     172.16.4.2/32    SR Adj. (lbl 15010)                no-op.          -       172.16.4.1
     172.16.6.2/32    SR Adj. (lbl 15015)                no-op.          -       172.16.6.1
     172.16.6.2/32    SR Adj. (lbl 15014)                no-op.          -       172.16.6.1
 Inbound Label  Type       Nexthop     Outbound Label  
 ------------------------------------------------------
 16             BGP        AGRO        -               
 17             BGP        MEDC        -               
 15010          SR (OSPF)  172.16.1.2  implicit-null   
 15011          SR (OSPF)  172.16.1.2  implicit-null   
 15014          SR (OSPF)  172.16.2.2  implicit-null   
 15015          SR (OSPF)  172.16.2.2  implicit-null   
 16002          SR (OSPF)  172.16.2.2  16002           
 16003          SR (OSPF)  172.16.2.2  16003           
 16011          SR (OSPF)  172.16.1.2  implicit-null   
 16012          SR (OSPF)  172.16.2.2  implicit-null   
 16013          SR (OSPF)  172.16.1.2  16013           

16 dev AGRO proto bgp 
17 dev MEDC proto bgp 
15010 via inet 172.16.1.2 dev eth0 proto ospf 
15011 via inet 172.16.1.2 dev eth0 proto ospf 
15014 via inet 172.16.2.2 dev eth1 proto ospf 
15015 via inet 172.16.2.2 dev eth1 proto ospf 
16002 as to 16002 via inet 172.16.2.2 dev eth1 proto ospf 
16003 as to 16003 via inet 172.16.2.2 dev eth1 proto ospf 
16011 via inet 172.16.1.2 dev eth0 proto ospf 
16012 via inet 172.16.2.2 dev eth1 proto ospf 
16013 as to 16013 via inet 172.16.1.2 dev eth0 proto ospf 
```

**P2**
```bash
Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
10.0.0.1          1 Full/-          1h58m59s          31.549s 172.16.2.1      eth0:172.16.2.2                      0     0     0
10.0.0.2          1 Full/-          1h58m59s          39.753s 172.16.4.2      eth1:172.16.4.1                      0     0     0
10.0.0.3          1 Full/-          1h58m59s          30.469s 172.16.5.2      eth2:172.16.5.1                      0     0     0


		OSPF Segment Routing database for ID 10.0.0.12

SR-Node: 10.0.0.1	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.1/32         SR Pfx (idx 1)            Pop(16001)       eth0       172.16.2.1
     172.16.1.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.1.2
     172.16.1.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.1.2
     172.16.2.1/32    SR Adj. (lbl 15015)                no-op.          -       172.16.2.2
     172.16.2.1/32    SR Adj. (lbl 15014)                no-op.          -       172.16.2.2

SR-Node: 10.0.0.12	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.12/32        SR Pfx (idx 12)                no-op.         lo          0.0.0.0
     172.16.5.1/32    SR Adj. (lbl 15007)            Pop(15007)       eth2       172.16.5.2
     172.16.5.1/32    SR Adj. (lbl 15006)            Pop(15006)       eth2       172.16.5.2
     172.16.2.2/32    SR Adj. (lbl 15009)            Pop(15009)       eth0       172.16.2.1
     172.16.2.2/32    SR Adj. (lbl 15008)            Pop(15008)       eth0       172.16.2.1
     172.16.4.1/32    SR Adj. (lbl 15011)            Pop(15011)       eth1       172.16.4.2
     172.16.4.1/32    SR Adj. (lbl 15010)            Pop(15010)       eth1       172.16.4.2

SR-Node: 10.0.0.13	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.13/32        SR Pfx (idx 13)    Swap(16013, 16013)       eth1       172.16.4.2
                                             Swap(16013, 16013)       eth2       172.16.5.2
     172.16.3.2/32    SR Adj. (lbl 15007)                no-op.          -       172.16.3.1
     172.16.3.2/32    SR Adj. (lbl 15006)                no-op.          -       172.16.3.1
     172.16.6.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.6.2
     172.16.6.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.6.2
     172.16.7.1/32    SR Adj. (lbl 15009)                no-op.          -       172.16.7.2
     172.16.7.1/32    SR Adj. (lbl 15008)                no-op.          -       172.16.7.2

SR-Node: 10.0.0.11	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.11/32        SR Pfx (idx 11)    Swap(16011, 16011)       eth0       172.16.2.1
     172.16.1.2/32    SR Adj. (lbl 15005)                no-op.          -       172.16.1.1
     172.16.1.2/32    SR Adj. (lbl 15004)                no-op.          -       172.16.1.1
     172.16.3.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.3.2
     172.16.3.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.3.2

SR-Node: 10.0.0.3	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.3/32         SR Pfx (idx 3)            Pop(16003)       eth2       172.16.5.2
     172.16.5.2/32    SR Adj. (lbl 15011)                no-op.          -       172.16.5.1
     172.16.5.2/32    SR Adj. (lbl 15010)                no-op.          -       172.16.5.1
     172.16.7.2/32    SR Adj. (lbl 15015)                no-op.          -       172.16.7.1
     172.16.7.2/32    SR Adj. (lbl 15014)                no-op.          -       172.16.7.1

SR-Node: 10.0.0.2	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.2/32         SR Pfx (idx 2)            Pop(16002)       eth1       172.16.4.2
     172.16.4.2/32    SR Adj. (lbl 15011)                no-op.          -       172.16.4.1
     172.16.4.2/32    SR Adj. (lbl 15010)                no-op.          -       172.16.4.1
     172.16.6.2/32    SR Adj. (lbl 15015)                no-op.          -       172.16.6.1
     172.16.6.2/32    SR Adj. (lbl 15014)                no-op.          -       172.16.6.1

 Inbound Label  Type       Nexthop     Outbound Label  
 ------------------------------------------------------
 15006          SR (OSPF)  172.16.5.2  implicit-null   
 15007          SR (OSPF)  172.16.5.2  implicit-null   
 15008          SR (OSPF)  172.16.2.1  implicit-null   
 15009          SR (OSPF)  172.16.2.1  implicit-null   
 15010          SR (OSPF)  172.16.4.2  implicit-null   
 15011          SR (OSPF)  172.16.4.2  implicit-null   
 16001          SR (OSPF)  172.16.2.1  implicit-null   
 16002          SR (OSPF)  172.16.4.2  implicit-null   
 16003          SR (OSPF)  172.16.5.2  implicit-null   
 16011          SR (OSPF)  172.16.2.1  16011           
 16013          SR (OSPF)  172.16.5.2  16013           
 16013          SR (OSPF)  172.16.4.2  16013 

15006 via inet 172.16.5.2 dev eth2 proto ospf 
15007 via inet 172.16.5.2 dev eth2 proto ospf 
15008 via inet 172.16.2.1 dev eth0 proto ospf 
15009 via inet 172.16.2.1 dev eth0 proto ospf 
15010 via inet 172.16.4.2 dev eth1 proto ospf 
15011 via inet 172.16.4.2 dev eth1 proto ospf 
16001 via inet 172.16.2.1 dev eth0 proto ospf 
16002 via inet 172.16.4.2 dev eth1 proto ospf 
16003 via inet 172.16.5.2 dev eth2 proto ospf 
16011 as to 16011 via inet 172.16.2.1 dev eth0 proto ospf 
16013 proto ospf 
	nexthop as to 16013 via inet 172.16.4.2 dev eth1 
	nexthop as to 16013 via inet 172.16.5.2 dev eth2
```

**PE3**
```bash
Neighbor ID     Pri State           Up Time         Dead Time Address         Interface                        RXmtL RqstL DBsmL
10.0.0.12         1 Full/-          4m59s             31.966s 172.16.5.1      eth0:172.16.5.2                      0     0     0
10.0.0.13         1 Full/-          4m52s             31.417s 172.16.7.1      eth1:172.16.7.2                      0     0     0

		OSPF Segment Routing database for ID 10.0.0.3

SR-Node: 10.0.0.1	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.1/32         SR Pfx (idx 1)    Swap(16001, 16001)       eth0       172.16.5.1
     172.16.1.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.1.2
     172.16.1.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.1.2
     172.16.2.1/32    SR Adj. (lbl 15015)                no-op.          -       172.16.2.2
     172.16.2.1/32    SR Adj. (lbl 15014)                no-op.          -       172.16.2.2

SR-Node: 10.0.0.12	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.12/32        SR Pfx (idx 12)            Pop(16012)       eth0       172.16.5.1
     172.16.2.2/32    SR Adj. (lbl 15009)                no-op.          -       172.16.2.1
     172.16.2.2/32    SR Adj. (lbl 15008)                no-op.          -       172.16.2.1
     172.16.4.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.4.2
     172.16.4.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.4.2
     172.16.5.1/32    SR Adj. (lbl 15007)                no-op.          -       172.16.5.2
     172.16.5.1/32    SR Adj. (lbl 15006)                no-op.          -       172.16.5.2

SR-Node: 10.0.0.13	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.13/32        SR Pfx (idx 13)            Pop(16013)       eth1       172.16.7.1
     172.16.3.2/32    SR Adj. (lbl 15007)                no-op.          -       172.16.3.1
     172.16.3.2/32    SR Adj. (lbl 15006)                no-op.          -       172.16.3.1
     172.16.6.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.6.2
     172.16.6.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.6.2
     172.16.7.1/32    SR Adj. (lbl 15009)                no-op.          -       172.16.7.2
     172.16.7.1/32    SR Adj. (lbl 15008)                no-op.          -       172.16.7.2

SR-Node: 10.0.0.11	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
      10.0.0.11/32        SR Pfx (idx 11)     Swap(16011, null)       eth1       172.16.7.1
     172.16.1.2/32    SR Adj. (lbl 15005)                no-op.          -       172.16.1.1
     172.16.1.2/32    SR Adj. (lbl 15004)                no-op.          -       172.16.1.1
     172.16.3.1/32    SR Adj. (lbl 15011)                no-op.          -       172.16.3.2
     172.16.3.1/32    SR Adj. (lbl 15010)                no-op.          -       172.16.3.2

SR-Node: 10.0.0.3	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.3/32         SR Pfx (idx 3)                no-op.         lo          0.0.0.0
     172.16.5.2/32    SR Adj. (lbl 15011)            Pop(15011)       eth0       172.16.5.1
     172.16.5.2/32    SR Adj. (lbl 15010)            Pop(15010)       eth0       172.16.5.1
     172.16.7.2/32    SR Adj. (lbl 15015)            Pop(15015)       eth1       172.16.7.1
     172.16.7.2/32    SR Adj. (lbl 15014)            Pop(15014)       eth1       172.16.7.1

SR-Node: 10.0.0.2	SRGB: [16000/23999]	SRLB: [15000/15999]	Algo.(s): SPF	MSD: 8

    Prefix or Link       Node or Adj. SID       Label Operation  Interface          Nexthop
------------------  ---------------------  --------------------  ---------  ---------------
       10.0.0.2/32         SR Pfx (idx 2)    Swap(16002, 16002)       eth0       172.16.5.1
                                              Swap(16002, null)       eth1       172.16.7.1
     172.16.4.2/32    SR Adj. (lbl 15011)                no-op.          -       172.16.4.1
     172.16.4.2/32    SR Adj. (lbl 15010)                no-op.          -       172.16.4.1
     172.16.6.2/32    SR Adj. (lbl 15015)                no-op.          -       172.16.6.1
     172.16.6.2/32    SR Adj. (lbl 15014)                no-op.          -       172.16.6.1

  Inbound Label  Type       Nexthop     Outbound Label      
 ----------------------------------------------------------
 16             BGP        AGRO        -                   
 17             BGP        MEDC        -                   
 15010          SR (OSPF)  172.16.5.1  implicit-null       
 15011          SR (OSPF)  172.16.5.1  implicit-null       
 15014          SR (OSPF)  172.16.7.1  implicit-null       
 15015          SR (OSPF)  172.16.7.1  implicit-null       
 16001          SR (OSPF)  172.16.5.1  16001               
 16002          SR (OSPF)  172.16.7.1  IPv4 Explicit Null  
 16002          SR (OSPF)  172.16.5.1  16002               
 16011          SR (OSPF)  172.16.7.1  IPv4 Explicit Null  
 16012          SR (OSPF)  172.16.5.1  implicit-null       
 16013          SR (OSPF)  172.16.7.1  implicit-null    

16 dev AGRO proto bgp 
17 dev MEDC proto bgp 
15010 via inet 172.16.5.1 dev eth0 proto ospf 
15011 via inet 172.16.5.1 dev eth0 proto ospf 
15014 via inet 172.16.7.1 dev eth1 proto ospf 
15015 via inet 172.16.7.1 dev eth1 proto ospf 
16001 as to 16001 via inet 172.16.5.1 dev eth0 proto ospf 
16002 proto ospf 
	nexthop as to 16002 via inet 172.16.5.1 dev eth0 
	nexthop as to 0 via inet 172.16.7.1 dev eth1 
16011 as to 0 via inet 172.16.7.1 dev eth1 proto ospf 
16012 via inet 172.16.5.1 dev eth0 proto ospf 
16013 via inet 172.16.7.1 dev eth1 proto ospf 
```

## Étape 3 : captures Wireshark

Capture de **L2** (PE1 — P2) puis de **L5** (P2 — PE3), filtre `mpls`, pendant `ping -c 5 -I 10.1.1.1 10.1.2.1` depuis CE-A1.

| Lien | Capture |
|---|---|
| L2 | [`lab6-L2.pcapng`](../captures/lab6-L2.pcapng) |
| L5 | [`lab6-L5.pcapng`](../captures/lab6-L5.pcapng) |

Observation attendue :

- **sur L2**, le label du dessus vaut **16003** (base du SRGB plus index de PE3), avec le label VPN en dessous ;
- **sur L5**, il ne reste que le label VPN, car P2 retire le label de transport (PHP) ;
- avec le filtre `mpls.label == 16003`, le label apparaît sur L2 et est absent de L5.

## Comparaison des résultats prédits et obtenus (laboratoires 3, 4 et 6)

### Prédit et obtenu, laboratoire par laboratoire

| Labo | Test | Prédit | Obtenu |
|---|---|---|---|
| 3 (LDP seul) | Requêtes du ping PE1 → PE3 sur L2 | Un label de transport | Label **24** |
| 3 | Requêtes sur L5 (P2 → PE3) | Aucun label : P2 retire le label (PHP) | Aucun label de PE3 sur L5 |
| 3 | Réponses sur L5 (PE3 → P2) | Un label, annoncé par P2 pour joindre PE1 | Label **16** (à confirmer : `show mpls ldp ipv4 binding` sur PE3 doit lier 16 à `10.0.0.1/32`) |
| 3 | Réponses sur L2 (P2 → PE1) | Aucun label (PHP) | `Confirmé` |
| 4 (L3VPN + LDP) | Ping CE-A1 → CE-A2 sur L2 | Deux labels : transport LDP puis VPN | `Voir capture` |
| 4 | Même ping sur L5 | Un label : VPN | `Confirmé` |
| 4 | AgroCam et MedCentre comparés | Même label de transport, label VPN différent | Relevé indirect (labo 5, vu depuis PE2 vers PE3) : transport **17** par P2 et **23** par P3, identiques pour les deux clients ; label VPN **16** (AgroCam) et **17** (MedCentre) : conforme |
| 6 (SR-MPLS) | Ping CE-A1 → CE-A2 sur L2 | [**16003** \| VPN] | `Confirmé` |
| 6 | Même ping sur L5 | [VPN] | `Confirmé` |
| 6 | Filtre `mpls.label == 16003` | Présent sur L2, absent de L5 | `Confirmé; voir capture` |

### Le même routeur avec deux protocoles

| Destination | Avec LDP (labo 3) | Avec SR-MPLS (labo 6, prédit) | Obtenu avec SR |
|---|---|---|---|
| PE3 (`10.0.0.3/32`) sur L2 | **24** | **16003** | `16003` |
| PE3 sur L5 | aucun (PHP) | aucun (PHP) | `aucun` |
| PE1 (`10.0.0.1/32`), réponses sur L5 | **16** | **16001** | `16001` |

### Ce que la comparaison montre

- Avec **LDP**, le label d'un même routeur **change d'un lien à l'autre** (24 sur L2, aucun sur L5) : chaque routeur choisit ses labels, et il faut capturer pour les connaître.
- Les labels LDP sont attribués dynamiquement et ne sont **pas stables** : le label de PE3 via P2 valait 24 au laboratoire 3 et 17 vu depuis PE2 au laboratoire 5, probablement parce que les routeurs P avaient été redémarrés entre-temps.
- Avec **SR-MPLS**, le label est **calculé** (base du SRGB + index) et identique sur tous les liens : **16003 pour PE3, 16001 pour PE1**. On peut le prédire avant la capture, ce qui rend la vérification possible.
- Dans les deux cas, P2 retire le label de transport avant de livrer le paquet à PE3 (PHP) : il n'y en a plus sur L5.

## Expérience facultative : un SRGB différent sur P2

Donner à P2 le SRGB `17000 - 24999` en gardant ses index (commande dans `lab6-configs.md`). Résultat attendu (prédit) : le label du dessus entre PE1 et P2 passe de 16003 à **17003**, parce que PE1 utilise le SRGB du voisin qui reçoit le paquet. C'est la raison pour laquelle le support recommande le même SRGB partout.

- [x] Expérience réalisée, SRGB rétabli à `16000 - 23999`
- Label observé entre PE1 et P2 : `16003`

## Questions du compte rendu

### 1. Combien de protocoles le cœur utilise-t-il maintenant pour les labels ? Que devient le problème de la diapositive 26 ?

Pour les labels de **transport**, le cœur n'utilise plus que **OSPF** (au lieu de OSPF et LDP) : les routeurs P ne font tourner aucun autre protocole. Les PE utilisent toujours MP-BGP, mais seulement pour les routes VPN et leurs labels VPN, comme avant.

Le problème de la diapositive 26 (un protocole de plus à faire fonctionner, avec ses sessions et sa table de labels par voisin qui pèsent sur la mémoire, et une convergence qui dépend de deux protocoles) **disparaît** pour le transport : les Prefix-SID et le SRGB sont annoncés par OSPF dans ses propres LSA (extensions de la RFC 8665). Il n'y a plus de session LDP ni de table de *bindings*, et la convergence ne dépend plus que de l'IGP.

### 2. Dans le TD (diapositive 52), P1 échange 16002 contre 16002. Pourquoi, et le retrouve-t-on dans la capture ?

**Pourquoi.** Tous les routeurs ont le **même SRGB** (`16000 - 23999`). Le label d'une destination est donc toujours la base du SRGB plus l'index de cette destination : pour PE2, 16000 + 2 = **16002**, sur n'importe quel routeur. Un routeur de transit comme P1 reçoit 16002 et renvoie 16002 vers le prochain saut sur le chemin de PE2 : le label est « échangé contre lui-même », car il désigne la destination et non le lien. Avec LDP, au contraire, chaque routeur choisit un label différent. Si les SRGB étaient différents, le label entrant et le label sortant ne seraient plus égaux : le label sortant serait celui du SRGB du voisin (voir l'expérience facultative).

**Dans la capture.** Ici, le chemin de PE1 vers PE3 ne traverse qu'un seul routeur P, et P2 est **l'avant-dernier saut** : il ne fait pas d'échange, il **retire** le label (PHP). On voit donc 16003 sur L2 et plus de label de transport sur L5, alors que dans le TD P1 est un routeur de transit. Un véritable échange 16003 → 16003 devrait apparaître sur un chemin à deux routeurs de transport, par exemple PE1 → P1 → P3 → PE3 après la panne du laboratoire 7 : `Voir laboratoire 7`.


### 3. Pourquoi ne voit-on pas 16012 sur le fil ? Que faudrait-il pour forcer ce chemin ?

La pile à imposer à PE1 pour joindre PE3 par P2 (tâche 3 du support) est `[16012 | 16003 | VPN]`, mais on ne voit sur le fil que `[16003 | VPN]`. La raison n'est pas que P2 est un routeur de cœur (le label 16003, lui aussi destiné à un routeur du cœur, est bien visible) : c'est que **P2 est le voisin direct de PE1**. Le label 16012 désigne P2 ; avec le PHP, il est retiré par l'avant-dernier saut de ce segment, qui est **PE1 lui-même**. Il n'est donc jamais envoyé sur L2.

De plus, le chemin par P2 est déjà **le plus court** (coût 20 contre 50 par P1 et P3) : OSPF y envoie le trafic sans aucune pile explicite, et la pile `[16003 | VPN]` suffit.

Pour **forcer** ce chemin dans le cas où il ne serait pas le plus court, il faudrait une politique **SR-TE** (liste de segments explicite imposée à PE1, par exemple avec le démon `pathd` de FRR). Cette partie n'est **pas testée** ici.

## Contrôle

- [x] LDP supprimé sur les six routeurs du cœur.
- [x] SR activé sur les six routeurs : base SR avec les six routeurs et le SRGB `16000 - 23999`.
- [x] Les labels 16001 à 16013 sont présents dans `ip -M route`.
- [x] La route de PE1 vers `10.0.0.3` utilise le label 16003.
- [x] Le ping de CE-A1 vers CE-A2 fonctionne de nouveau.
- [x] Capture L2 : 16003 au-dessus du label VPN.
- [x] Capture L5 : seulement le label VPN.
- [x] Tableaux de comparaison complétés avec les relevés des laboratoires 3, 4 et 6.
- [x] Expérience facultative du SRGB réalisée et rétablie.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Voisins OSPF : `![ospf neighbor](../docs/img/lab6/lab6-ospf-neighbor.png)`
- Base SR : `![base sr](../docs/img/lab6/lab6-ospf-database-sr.png)`
- Table des labels : `![mpls table](../docs/img/lab6/lab6-mpls-table.png)`
- Route de PE1 vers PE3 : `![route pe3](../docs/img/lab6/lab6-route-pe3.png)`
- Capture sur L2 : `![capture L2](../docs/img/lab6/lab6-capture-L2.png)`
- Capture sur L5 : `![capture L5](../docs/img/lab6/lab6-capture-L5.png)`
- Ping CE-A1 → CE-A2 : `![ping](../docs/img/lab6/lab6-ping.png)`

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| `Can't open configuration file /etc/frr/vtysh.conf due to 'No such file or directory'` | `vtysh` cherche un fichier de réglages facultatif qui n'existe pas dans le nœud | Simple avertissement. `touch /etc/frr/vtysh.conf` le fait disparaître |
| `<à garder seulement si rencontré>` La base SR ne liste que le routeur local | Les LSA opaques ne sont échangés que si les voisins se sont annoncés capables de les traiter | `vtysh -c 'clear ip ospf neighbor'` sur chaque routeur, puis attendre 40 secondes |

## Limites et écarts avec le support

- **Pile `[16012 | 16003 | VPN]` non visible sur le fil.** Seule la pile `[16003 | VPN]` est observée : 16012 désigne le voisin direct de PE1 et est retiré par PE1 lui-même (PHP). Forcer ce chemin demande SR-TE, non testé ici.
- **SR-MPLS expérimental dans FRR.** Les commandes viennent de la documentation du guide, rédigée pour une version plus récente que la version 8.4 installée.
- **Pas de coexistence LDP et SR.** LDP est supprimé avant d'activer SR : les deux n'ont pas été comparés en parallèle sur le même réseau.
- **Comparaison LDP et SR.** Les labels LDP ont été relevés à des moments différents (laboratoires 3 et 4) et ne sont pas stables entre deux redémarrages.

## Ce que j'ai appris

- Avec SR-MPLS, le cœur n'a plus besoin de LDP : **OSPF annonce lui-même les labels**, ce qui supprime un protocole, ses sessions et sa table de labels.
- Le label d'un routeur est **calculé** (base du SRGB + index) et **identique sur tous les liens** : on peut le prédire avant de capturer.
- Il faut le **même SRGB partout** : sinon le label change d'un routeur à l'autre.
- Le PHP s'applique aussi à SR : l'avant-dernier saut retire le label de transport, donc le label d'un voisin direct n'apparaît jamais sur le fil.
- Les labels LDP, eux, sont attribués dynamiquement et peuvent changer après un redémarrage.
- Le VPN (labels VPN en MP-BGP) fonctionne sur n'importe quel transport étiqueté : seul le label du dessus change.

## Suite

[Laboratoire 7 : panne de lien et TI-LFA](lab7.md)
