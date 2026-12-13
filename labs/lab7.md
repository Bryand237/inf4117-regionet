# Laboratoire 7 : panne de lien et TI-LFA

**Durée prévue :** 45 min · **Date :** `13/12/2026` · **Statut :** terminé

## Objectif

Vérifier la protection locale du lien critique **PE1 — P2** (tâche 4, diapositives 30 et 40) et **mesurer** ce qu'elle apporte :

- calculer sur papier le chemin de secours que **TI-LFA** doit utiliser ;
- couper le lien L2 pendant un flux de pings et mesurer l'interruption **avec** puis **sans** TI-LFA ;
- chercher dans une capture la pile de labels de réparation.

Le laboratoire s'appuie sur le transport SR-MPLS du [laboratoire 6](lab6.md) et sur le VPN du [laboratoire 4](lab4.md).

## Topologie

Rappel des chemins de PE1 vers PE3 (liens et coûts du [laboratoire 3](lab3.md)) :

| Chemin | Route | Coût |
|---|---|---|
| Normal (exigé par MedCentre) | PE1 → P2 → PE3 (L2 puis L5) | 10 + 10 = **20** |
| Après la panne de L2 | PE1 → P1 → P3 → PE3 (L1, L3, L7) | 10 + 30 + 10 = **50** |

Le lien **L2 (PE1 eth1 — P2 eth0)** est celui que TI-LFA doit protéger. Il se coupe avec `ip link set eth1 down` sur PE1.

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04, serveur GNS3 local |
| Image des nœuds | `inf4117-lab` (construite au [laboratoire 0](lab0.md)) |
| FRR | 8.4 (`FRRouting 8.4_git`) |
| Nœuds démarrés | les 6 routeurs du cœur, les 4 CE et SRV |

## Étape 0 : prérequis

- SR-MPLS fonctionne (laboratoire 6) : un ping de CE-A1 vers CE-A2 réussit.
- Le ping des CE accepte un intervalle de 50 ms (`ping` d'iputils, pas celui de BusyBox) : `ping -c 1 -i 0.05 127.0.0.1` n'est pas refusé.

## Étape 1 : calcul sur papier

Si L2 tombe, le chemin après convergence est PE1 → P1 → P3 → PE3 (coût 50). **P1 n'est pas un simple relais de secours** : son propre chemin vers PE3 repasse par PE1.

| Depuis | Vers PE3 | Chemin | Coût |
|---|---|---|---|
| PE1 (avant la panne) | par P2 | PE1 → P2 → PE3 | 10 + 10 = 20 |
| PE1 (après la panne de L2) | par P1 puis P3 | PE1 → P1 → P3 → PE3 | 10 + 30 + 10 = 50 |
| P1 (avant de reconverger) | par PE1 | P1 → PE1 → P2 → PE3 | 10 + 10 + 10 = 30 |
| P1 | par P3 | P1 → P3 → PE3 | 30 + 10 = 40 |

P1 préfère passer par PE1 (30 contre 40) : si PE1 lui envoyait simplement les paquets avec le label 16003, P1 les renverrait vers PE1. TI-LFA doit donc **ajouter un segment** : aller jusqu'à P3, puis à PE3. P3 convient parce qu'il joint PE3 directement par L7 (coût 10), sans passer par L2 ni par PE1.

**Pile de réparation prédite :** `[16013 | 16003 | VPN]`, c'est-à-dire « va jusqu'à P3 (16013), puis à PE3 (16003) ». C'est une **prédiction à confirmer**, pas un résultat vérifié.

## Étape 2 : activer TI-LFA

TI-LFA exige des interfaces point à point, déjà configurées au [laboratoire 3](lab3.md). Sur les six routeurs du cœur (PE1 d'abord, pour vérifier que la commande est acceptée) :

```bash
vtysh <<'EOF'
configure terminal
router ospf
 fast-reroute ti-lfa
exit
end
write memory
EOF
```

Contrôle :

```bash
vtysh -c 'show running-config' | grep fast-reroute
vtysh -c 'show ip route 10.0.0.3'
```

La commande est acceptée par FRR 8.4. Chemin de secours (repéré par `b`) affiché par `show ip route 10.0.0.3` sur PE1.

## Étape 3 : mesure avec TI-LFA

Sur **CE-A1** :

```bash
ping -I 10.1.1.1 -i 0.05 -c 600 10.1.2.1 | tee /tmp/avec-tilfa.txt
```

Pendant l'envoi, après environ 5 secondes, sur **PE1** :

```bash
ip link set eth1 down
```

Le lien est coupé avec `ip link set down`, **pas** avec la fonction *Suspend* de GNS3 : *Suspend* laisse l'interface active, donc PE1 ne détecte la panne qu'au bout du délai de détection d'OSPF, ce qui ne teste pas TI-LFA (c'est le rôle de BFD dans un vrai réseau, diapositive 30).

Une fois le ping terminé, sur CE-A1 : `tail -3 /tmp/avec-tilfa.txt`. Puis, sur PE1, remettre le lien : `ip link set eth1 up`, et attendre environ une minute que le réseau reconverge.

## Étape 4 : mesure sans TI-LFA

Sur PE1 :

```bash
vtysh <<'EOF'
configure terminal
router ospf
 no fast-reroute ti-lfa
exit
end
EOF
```

Même test, avec le fichier `/tmp/sans-tilfa.txt`.

## Résultats des mesures

L'interruption vaut le nombre de paquets perdus multiplié par 0,05 s.

| Essai | Paquets perdus | Interruption estimée |
|---|---|---|
| Sans TI-LFA | 1 sur 600 (599 reçus, 0,166 % de perte) | environ 50 ms |
| Avec TI-LFA | 1 sur 600 (599 reçus, 0,166 % de perte) | environ 50 ms |

Les deux mesures sont **identiques**. Avec un ping toutes les 50 ms, un seul paquet perdu signifie une interruption comprise entre 0 et 100 ms : la mesure ne peut pas distinguer 10 ms de 40 ms.

Essai complémentaire, avec le calcul d'OSPF ralenti (`timers throttle spf 1000 1000 1000` dans `router ospf` sur les six routeurs, rétabli ensuite par `no timers throttle spf`) :

## Étape 5 : captures Wireshark

Captures sur **L1** (PE1 — P1) et **L2** (PE1 — P2), filtre `mpls`, lancées **avant** la coupure de L2.

| Lien | Capture |
|---|---|
| L1 | [`lab7-L1.pcapng`](../captures/lab7-L1.pcapng) |
| L2 | [`lab7-L2.pcapng`](../captures/lab7-L2.pcapng) |

Observations :

| Lien | Moment | Pile observée (requêtes) | Réponses |
|---|---|---|---|
| L2 | avant la coupure | `[16003 \| 16]` : transport vers PE3 puis label VPN d'AgroCam | un seul label (VPN) |
| L1 | après la coupure | `[16003 \| 16]` | un seul label (VPN) |

- **Avant la coupure**, le ping passe par L2 avec le label de transport 16003 (SRGB 16000 + index 3) et le label VPN 16.
- **Après la coupure**, du trafic apparaît sur L1, qui n'en porte pas en temps normal : c'est le chemin PE1 → P1 → P3 → PE3 obtenu après la reconvergence d'OSPF, avec la même pile `[16003 | VPN]`.
- Les requêtes font 106 octets et les réponses 102 : quatre octets de moins, soit un label de moins (le label de transport a été retiré avant PE1, PHP).
- **Aucun paquet à trois labels** (`16013`, `16003`, VPN) n'a été observé, même après avoir ralenti OSPF : la pile de réparation prédite n'a pas été vue sur le fil.

### Comparaison prédit et obtenu

| Test | Prédit | Obtenu |
|---|---|---|
| Pile sur L2 avant la panne | `[16003 \| VPN]` | `[16003 \| 16]` |
| Pile de réparation juste après la coupure | `[16013 \| 16003 \| VPN]` sur L1, un label de moins sur L3 | non observée |
| Pile après reconvergence d'OSPF | `[16003 \| VPN]` sur L1 | `[16003 \| 16]` |
| Échange `16003` → `16003` sur P1 (comme dans le TD) | visible entre L1 et L3 | `Confirmer` |
| Interruption avec TI-LFA | quelques dizaines de ms (diapositive 30) | environ 50 ms |
| Interruption sans TI-LFA | plus longue qu'avec TI-LFA | environ 50 ms (identique) |

Explication probable de l'absence de pile de réparation (hypothèse, à confirmer) : FRR calcule le chemin de secours mais le noyau Linux ne sait pas l'utiliser. Vérification possible sur PE1 : `vtysh -c 'show ip route 10.0.0.3'` (chemin de secours `b` connu de FRR) comparé à `ip route show 10.0.0.3` (le noyau ne montre que le chemin par P2). Résultat : `10.0.0.3 nhid 305  encap mpls  16003 via 172.16.1.2 dev eth0 proto ospf metric 20`

## Questions du compte rendu

### 1. Pourquoi P1 seul ne suffit-il pas, et pourquoi P3 convient-il ? La pile prédite est-elle celle de la capture ?

**P1 seul ne suffit pas** parce que son propre chemin vers PE3 repasse par PE1 : coût 30 par PE1 et P2, contre 40 par P3 (voir le tableau de l'étape 1). Si PE1 se contentait de lui envoyer le paquet avec le label 16003, P1 le renverrait vers PE1, qui est la source du problème : le paquet bouclerait au lieu de rejoindre PE3.

**P3 convient** parce qu'il atteint PE3 directement par L7 (coût 10), sans passer par L2 ni par PE1, et parce que PE1 l'atteint par P1 sans utiliser L2 (coût 10 + 30 = 40). TI-LFA impose donc le segment `16013` pour amener le paquet jusqu'à P3, puis `16003` pour le conduire à PE3 : pile `[16013 | 16003 | VPN]`.

Le calcul ne dépend pas seulement du poids final du chemin : le chemin de secours doit surtout être **sans boucle**, c'est-à-dire ne pas repasser par le lien en panne ni par le routeur qui protège.

**La pile prédite n'a pas été observée sur le fil** : seule la pile `[16003 | VPN]` apparaît, avant la coupure sur L2 et après la reconvergence sur L1. 
```bashRouting entry for 10.0.0.3/32
  Known via "ospf", distance 110, metric 131070, best
  Last update 00:01:39 ago
  * 172.16.2.2, via eth1, label 16003, weight 1, backup 0
      b 172.16.1.2, via eth0, label 16013/16003, weight 1
```

### 2. Quelle est l'interruption mesurée avec et sans TI-LFA ? Est-elle dans les « quelques dizaines de millisecondes » de la diapositive 30 ?

**Mesures :** 1 paquet perdu sur 600 dans les deux cas, soit une interruption d'environ **50 ms** (avec une résolution de 50 ms), **identique avec et sans TI-LFA**.

L'ordre de grandeur (quelques dizaines de millisecondes) est compatible avec la diapositive 30, mais cette valeur **ne peut pas être attribuée à TI-LFA**, puisque la mesure sans TI-LFA est la même. Raisons :

- **Détection instantanée.** `ip link set down` fait tomber l'interface tout de suite : PE1 n'attend aucun délai de détection.
- **Reconvergence rapide d'OSPF.** Avec six routeurs, le calcul est très court ; le délai de calcul par défaut de FRR est de l'ordre de 50 ms, ce qui correspond à un seul paquet perdu.
- **Résolution de la mesure.** Un ping toutes les 50 ms ne distingue pas 10 ms de 40 ms.
- **Logiciel et noyau Linux.** C'est FRR qui reprogramme les routes du noyau, en logiciel, et le noyau n'a pas de chemin de secours précalculé : TI-LFA ne peut pas gagner de temps sur une reconvergence aussi rapide.
- **Fonction expérimentale.** TI-LFA est expérimental dans FRR, dans une version plus ancienne que la documentation du guide.

### 3. Qui bascule le trafic, et en quoi est-ce différent d'un routeur de cœur d'opérateur ?

C'est **FRR, en logiciel**, qui bascule le trafic : `ospfd` calcule les routes (et le chemin de secours), puis `zebra` reprogramme les routes du noyau Linux, qui transfère ensuite les paquets. Le noyau ne connaît pas de chemin de secours précalculé : tant que FRR n'a pas reprogrammé la route, le trafic n'a pas de chemin. Ce mécanisme n'est donc **pas plus performant** qu'un routeur d'opérateur, il l'est moins.

Dans un routeur de cœur d'opérateur, le chemin de secours est **installé à l'avance dans le matériel de transfert** (la FIB). À la détection de la panne (rapide, par exemple avec BFD), le matériel bascule lui-même sur ce chemin en quelques millisecondes, **sans attendre** le plan de contrôle (OSPF) ni le calcul d'un nouveau chemin.

### 4. L'exigence de MedCentre est-elle remplie : chemin par P2 et secours rapide ? Qu'est-ce qui n'est pas démontré ?

- **Chemin par P2 : oui.** Le trafic de PE1 vers PE3 passe par P2 (coût 20 contre 50), ce qu'on a observé aux laboratoires 3 et 6 (route par P2, label 16003 sur L2). Ce chemin vient des **coûts OSPF** : il est le même pour AgroCam et pour MedCentre, et ne résulte d'aucune politique propre à MedCentre.
- **Secours rapide : non démontré.** Le chemin de secours est calculé par FRR, mais l'interruption mesurée est la même avec et sans TI-LFA (environ 50 ms), et la pile de réparation n'a pas été vue sur le fil.
- **Ce qui n'est pas démontré dans cette maquette :** la bascule de TI-LFA elle-même, une détection rapide de panne (BFD), un chemin imposé à MedCentre seul ou forcé par P2 quand il n'est pas le plus court (SR-TE), et le comportement d'un vrai routeur de cœur.

## Contrôle

- [x] SR-MPLS fonctionne avant la panne (ping CE-A1 → CE-A2).
- [x] `fast-reroute ti-lfa` est accepté sur les six routeurs.
- [x] Mesure avec TI-LFA faite (`/tmp/avec-tilfa.txt`).
- [x] Mesure sans TI-LFA faite (`/tmp/sans-tilfa.txt`).
- [x] Les deux mesures sont reportées dans le tableau.
- [x] Capture sur L2 avant la coupure et sur L1 après : pile `[16003 | VPN]`.
- [x] Essai avec le calcul d'OSPF ralenti réalisé, puis `no timers throttle spf` rétabli.
- [x] Le lien L2 est rétabli (`ip link set eth1 up`).
- [x] Questions 1 à 4 rédigées.

## Preuves

Ajouter les images dans `docs/img/` et les référencer ici.

- Commande acceptée et chemin de secours : `![ti-lfa](../docs/img/lab7/lab7-ti-lfa.png)`
- Mesure avec TI-LFA : `![avec ti-lfa](../docs/img/lab7/lab7-avec-tilfa.png)`
- Mesure sans TI-LFA : `![sans ti-lfa](../docs/img/lab7/lab7-sans-tilfa.png)`
- Capture sur L2 avant la coupure : `![capture L2](../docs/img/lab7/lab7-capture-L2.png)`
- Capture sur L1 après la coupure : `![capture L1](../docs/img/lab7/lab7-capture-L1.png)`

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| `Can't open configuration file /etc/frr/vtysh.conf due to 'No such file or directory'` | `vtysh` cherche un fichier de réglages facultatif qui n'existe pas dans le nœud | Simple avertissement. `touch /etc/frr/vtysh.conf` le fait disparaître |
| Mesures identiques avec et sans TI-LFA, et aucune pile à trois labels dans les captures | Détection immédiate par `ip link set down`, reconvergence OSPF très rapide sur six routeurs, secours calculé par FRR mais probablement non utilisable par le noyau Linux | Pas de correction possible dans cette maquette : c'est une limite à documenter (voir ci-dessous) |

## Limites et écarts avec le support

- **Mesures de TI-LFA comparées aux dizaines de millisecondes annoncées.** L'interruption mesurée (environ 50 ms, avec une résolution de 50 ms) est de l'ordre annoncé, mais elle est **identique avec et sans TI-LFA** : elle ne démontre pas l'apport de TI-LFA.
- **Pile de réparation non vue sur le fil.** La pile `[16013 | 16003 | VPN]` est une prédiction calculée sur papier, non observée dans les captures.
- **Bascule logicielle.** Le noyau Linux ne connaît pas de chemin de secours précalculé : la comparaison avec un routeur de cœur d'opérateur (secours installé dans le matériel) n'est pas possible dans cette maquette.
- **Détection de panne.** La coupure par `ip link set down` est détectée instantanément ; BFD n'a pas été testé.
- **TI-LFA expérimental dans FRR**, dans une version (8.4) plus ancienne que la documentation du guide.
- **Chemin imposé à MedCentre.** Le chemin par P2 vient des coûts OSPF et non d'une politique propre à MedCentre ; SR-TE n'a pas été testé.

## Ce que j'ai appris

- Un chemin de secours doit être **sans boucle** : P1 seul ne convient pas parce que son propre chemin vers PE3 repasse par PE1, alors que P3 joint PE3 sans passer par le lien en panne.
- TI-LFA répare avec une **pile de labels** (ici `[16013 | 16003 | VPN]`) : un segment pour atteindre le routeur intermédiaire, puis un segment vers la destination.
- Une mesure n'est valable que si sa **résolution** suffit : avec un ping toutes les 50 ms, 10 ms et 40 ms sont indiscernables.
- Une protection rapide demande un chemin de secours **installé à l'avance dans le matériel de transfert** ; en logiciel sur un noyau Linux, le gain est limité.
- Couper un lien avec `ip link set down` plutôt qu'avec *Suspend* évite d'attendre le délai de détection d'OSPF.
- Il vaut mieux documenter honnêtement une limite (secours non démontré) que forcer un résultat.


## Suite

Le dernier laboratoire est terminé : il reste à assembler le compte rendu final (voir les livrables du guide : configurations de chaque nœud, captures, compte rendu par laboratoire, section « limites et écarts avec le support », comparaison de DMVPN, L3VPN et EVPN-VPWS, déclaration d'usage des outils d'IA).
