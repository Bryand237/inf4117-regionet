# Laboratoire 3 : cœur MPLS avec OSPF et LDP

**Durée prévue :** 45 min · **Date :** `09/12/2026` · **Statut :** terminé

## Objectif

Construire le transport de l'opérateur RégioNet et observer les **labels de transport** (diapositives 22 et 26) :

- **OSPF** calcule les routes et annonce les loopbacks des six routeurs du cœur.
- **LDP** distribue les labels MPLS associés à ces routes.

Le laboratoire utilise la **partie B** du projet GNS3, limitée aux six routeurs du cœur. Les clients (CE) et le serveur arrivent au [laboratoire 4](lab4.md).

## Topologie

Les six routeurs du cœur appartiennent à l'AS 65010.

| Lien | Extrémités | Sous-réseau | Coût OSPF |
|---|---|---|---|
| L1 | PE1 eth0 — P1 eth0 | 172.16.1.0/30 (PE1 .1, P1 .2) | 10 |
| L2 | PE1 eth1 — P2 eth0 | 172.16.2.0/30 (PE1 .1, P2 .2) | 10 |
| L3 | P1 eth1 — P3 eth0 | 172.16.3.0/30 (P1 .1, P3 .2) | **30** |
| L4 | P2 eth1 — PE2 eth0 | 172.16.4.0/30 (P2 .1, PE2 .2) | 10 |
| L5 | P2 eth2 — PE3 eth0 | 172.16.5.0/30 (P2 .1, PE3 .2) | 10 |
| L6 | P3 eth1 — PE2 eth1 | 172.16.6.0/30 (P3 .1, PE2 .2) | 10 |
| L7 | P3 eth2 — PE3 eth1 | 172.16.7.0/30 (P3 .1, PE3 .2) | 10 |

| Routeur | Loopback et router-id |
|---|---|
| PE1 | 10.0.0.1/32 |
| PE2 | 10.0.0.2/32 |
| PE3 | 10.0.0.3/32 |
| P1 | 10.0.0.11/32 |
| P2 | 10.0.0.12/32 |
| P3 | 10.0.0.13/32 |

Le coût 30 du lien L3 est voulu :

- **Chemin normal** de PE1 vers PE3 : PE1 → P2 → PE3, coût 20 (c'est le chemin exigé par MedCentre).
- **Chemin lointain** : PE1 → P1 → P3 → PE3, coût 50, que le trafic n'emprunte qu'en cas de panne.
- Le lien L2 (PE1 — P2) est celui que TI-LFA devra protéger au laboratoire 7.

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| FRR | 8.4 (`FRRouting 8.4_git`) |
| Noyau | `7.0.0-44-generic` |

FRR 8.4 est plus ancien que la documentation 10.x citée par le guide : certaines commandes de SR-MPLS et de TI-LFA (laboratoires 6 et 7) pourraient manquer, ce qu'on vérifiera à ce moment-là.

## Étape 1 : préparer les nœuds

1. Démarrer les six routeurs du cœur (PE1, PE2, PE3, P1, P2, P3). Les CE et SRV restent éteints.
2. Sur chaque routeur, lancer le réglage MPLS du noyau, lancer les images FRR et activer les interfaces utilisées :

```bash
sh /usr/local/bin/mpls-init.sh
/usr/lib/frr/frrinit.sh start
ip link set eth0 up; ip link set eth1 up    # et eth2 pour P2 et P3
```

`mpls-init.sh` est perdu à chaque redémarrage d'un nœud : le relancer avant de configurer.

## Étape 2 : interfaces et OSPF

Chaque routeur reçoit ses adresses, ses coûts et OSPF. Exemple pour **PE1**, appliqué avec `vtysh -f` :

```bash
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
```

Les cinq autres routeurs suivent le même modèle avec les valeurs des tableaux de la topologie. Les blocs complets sont dans [`lab3-configs.md`](lab3-configs.md).

Les liens sont déclarés en **point à point**, ce que TI-LFA exigera au laboratoire 7.

## Étape 3 : LDP

LDP est activé uniquement sur les interfaces tournées vers le cœur, avec la loopback comme adresse de transport. Exemple pour **PE1** :

```bash
vtysh -c 'configure terminal' -c 'mpls ldp' -c 'router-id 10.0.0.1' \
  -c 'address-family ipv4' -c 'discovery transport-address 10.0.0.1' \
  -c 'interface eth0' -c 'exit' -c 'interface eth1' -c 'exit' \
  -c 'exit-address-family' -c 'end' -c 'write memory'
```

**Écart avec le guide :** le guide place la configuration LDP dans le fichier appliqué avec `vtysh -f`. Avec FRR 8.4, ce bloc est partiellement refusé (voir « Problèmes rencontrés »). LDP est donc configuré par une commande `vtysh -c` séparée, qui enchaîne les lignes comme une saisie manuelle, avec un `exit` après chaque `interface`.

## Étape 4 : vérifications

Sur chaque routeur, dans `vtysh` (ou avec `vtysh -c '...'`) :

```bash
show ip ospf neighbor
show ip route ospf
show mpls ldp discovery
show mpls ldp neighbor
show mpls ldp ipv4 binding
```

Puis dans le shell :

```bash
ip -M route
```

Résultat attendu :

- Tous les voisins OSPF sont **Full**.
- La route de PE1 vers `10.0.0.3/32` passe par **P2**, avec un coût de 20.
- Les voisins LDP sont **OPERATIONAL**.
- Chaque loopback a un label lié.
- `ip -M route` affiche la table des labels du noyau (la LFIB).

**Résultat obtenu :** `<coller ici les sorties sur PE1>`

## Étape 5 : captures Wireshark

Deux captures, une par lien, avec le filtre `mpls || ldp` pendant `ping -c 5 -I 10.0.0.1 10.0.0.3` lancé depuis PE1 :

| Lien | Capture |
|---|---|
| L2 (PE1 — P2) | [`lab3-L2.pcapng`](../captures/lab3-L2.pcapng) |
| L5 (P2 — PE3) | [`lab3-L5.pcapng`](../captures/lab3-L5.pcapng) |

Observations :

| Lien | Sens | Label observé | Explication |
|---|---|---|---|
| L2 | PE1 → P2 (requêtes) | **24** | Label que P2 a annoncé à PE1 pour joindre `10.0.0.3/32` |
| L5 | P2 → PE3 (requêtes) | aucun | P2 est l'avant-dernier saut : il retire le label (PHP, diapositive 22) |
| L5 | PE3 → P2 (réponses) | **16** | Label que P2 a annoncé à PE3 pour joindre `10.0.0.1/32` (PE1) : ce n'est pas le label de PE3 |

Prédiction à confirmer : sur L2, les réponses (P2 → PE1) n'ont pas de label, pour la même raison (PHP) : `Vrai`.

Messages LDP : Hello (UDP 646) `Oui`.

## Questions du compte rendu

### 1. Notez le label de PE3 vu sur chaque lien. Est-il le même partout ?

| Lien | Label de PE3 (`10.0.0.3/32`) |
|---|---|
| L2 (PE1 → P2) | **24** |
| L5 (P2 → PE3) | **aucun** (PHP) |

Le label de PE3 **n'est pas le même sur chaque lien**. Sur L2 il vaut 24, et sur L5 il n'y en a plus : P2 retire le label avant de livrer le paquet à PE3.

Le **16** vu sur L5 appartient aux paquets de réponse (PE3 → P2). C'est le label annoncé par P2 à PE3 pour joindre PE1 (`10.0.0.1/32`), donc un autre préfixe : il ne peut pas se comparer au label de PE3. Pour le vérifier, `show mpls ldp ipv4 binding` sur PE3 doit lier 16 à `10.0.0.1/32`.

Un label LDP n'a de sens que **sur un lien** (portée locale) : chaque routeur choisit lui-même le label que son voisin amont doit utiliser pour atteindre un préfixe, et le routeur qui précède la destination le retire (PHP). C'est la réponse à garder pour la comparaison avec SR-MPLS au laboratoire 6, où le label d'un routeur est le même partout.

### 2. Combien de protocoles faut-il pour que le cœur transporte du trafic étiqueté ? Quel inconvénient la diapositive 26 y voit-elle ?

**Deux protocoles** :

- **OSPF** calcule les routes et annonce les loopbacks ;
- **LDP** distribue les labels associés à ces routes.

Inconvénients de ce montage :

- **Mémoire.** LDP est un protocole de plus à faire tourner : une découverte (Hello en UDP 646) et une session TCP par voisin, et une table de labels (*bindings*) à garder dans chaque routeur. `show mpls ldp ipv4 binding` liste les labels reçus de chaque voisin pour chaque préfixe.
- **Convergence.** Après une panne, OSPF doit d'abord recalculer les routes, puis LDP doit mettre à jour les labels : le rétablissement dépend de deux protocoles.

## Contrôle

- [x] Tous les voisins OSPF sont en état **Full**.
- [x] La route de PE1 vers `10.0.0.3/32` passe par P2 (coût 20).
- [x] Les voisins LDP sont **OPERATIONAL**.
- [x] Chaque loopback a un label lié (`show mpls ldp ipv4 binding`).
- [x] `ip -M route` affiche la table des labels.
- [x] Capture L2 : un label de transport sur les paquets PE1 → P2.
- [x] Capture L5 : aucun label sur P2 → PE3 (PHP).
- [x] Hello LDP et Label Mapping observés.
- [x] Les deux captures sont enregistrées.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Voisins OSPF : `![ospf neighbor](../docs/img/lab3/lab3-ospf-neighbor.png)`
- Routes OSPF de PE1 : `![ospf route](../docs/img/lab3/lab3-ospf-route.png)`
- Voisins LDP : `![ldp neighbor](../docs/img/lab3/lab3-ldp-neighbor.png)`
- Labels liés : `![ldp binding](../docs/img/lab3/lab3-ldp-binding.png)`
- Table des labels du noyau : `![ip m route](../docs/img/lab3/lab3-ip-m-route.png)`
- Capture sur L2 : `![capture L2](../docs/img/lab3/lab3-capture-L2.png)`
- Capture sur L5 : `![capture L5](../docs/img/lab3/lab3-capture-L5.png)`

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| `show mpls ldp neighbor`, `binding` et `discovery` n'affichent rien | À l'application de la configuration avec `vtysh -f`, les lignes `address-family ipv4`, `discovery transport-address` et `exit-address-family` du bloc LDP ont été refusées (`Unknown command`). LDP n'avait alors aucune interface activée. FRR tournait pourtant bien : `ps` listait zebra, ospfd, ldpd, etc. | Configurer LDP avec la commande `vtysh -c` de l'étape 3, ou saisir les lignes à la main dans `vtysh` avec un `exit` après chaque `interface`. Vérifier ensuite avec `show mpls ldp discovery` |
| `Can't open configuration file /etc/frr/vtysh.conf due to 'No such file or directory'` | `vtysh` cherche un fichier de réglages facultatif qui n'existe pas dans le nœud | Simple avertissement. `touch /etc/frr/vtysh.conf` le fait disparaître |

## Ce que j'ai appris

- Un cœur MPLS à base de LDP demande **deux protocoles** : OSPF pour les routes, LDP pour les labels.
- Un label LDP est **local à un lien** : le label d'un même préfixe change d'un lien à l'autre.
- Le **PHP** retire le label de transport au dernier saut avant la destination : il n'y a plus de label entre P2 et PE3.
- LDP dépend d'OSPF : les sessions utilisent les loopbacks, qui doivent être joignables.
- Une configuration acceptée à la main n'est pas toujours acceptée depuis un fichier : toujours vérifier avec les commandes `show`.

## Suite

[Laboratoire 4 : L3VPN pour AgroCam et MedCentre](lab4.md)
