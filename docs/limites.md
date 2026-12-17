# Limites et écarts avec le support

Ce document recense ce qui **diffère du support de cours et du guide**, et ce que la maquette **n'a pas pu démontrer**, avec les résultats réellement observés dans les laboratoires. Il répond au livrable 4 du guide : le conflit de l'extranet (laboratoire 5), la pile `[16012 | 16003 | VPN]` non reproduite sur le fil (laboratoire 6) et les mesures de TI-LFA comparées aux dizaines de millisecondes annoncées (laboratoire 7).

Dernière mise à jour : 14/12/2026.

## 1. Résumé

| # | Limite ou écart | Labo | Nature | En deux mots |
|---|---|---|---|---|
| 1 | Maquette réduite | tous | Écart de périmètre | 3 PE et 3 P (au lieu de 4 PE et 3 P), 4 sites clients et un serveur (au lieu de 7 sites) |
| 2 | FRR au lieu d'IOS-XE, en version 8.4 | tous | Écart d'outil | Même concepts, syntaxe différente, fonctions SR expérimentales dans une version plus ancienne que la documentation du guide |
| 3 | Clé partagée à la place de certificats | 1, 2 | Écart avec la diapositive 13 | Acceptable en laboratoire, non conforme à la recommandation du support |
| 4 | Extensions et expériences facultatives non réalisées | 1, 2 | Non couvert | DMVPN, NAT-T, certificats, suite obsolète, mauvaise clé |
| 5 | Conflit de l'extranet sur `10.1.1.0/24` | 5 | Cas non prévu par le corrigé (diapositive 43) | Un seul des deux clients reçoit les réponses du serveur |
| 6 | Expérience du SRGB différent non concluante | 6 | Résultat inattendu | Label resté à `16003` au lieu de `17003` |
| 7 | Pile `[16012 \| 16003 \| VPN]` non visible sur le fil | 6 | Prédiction non reproduite | Seule la pile `[16003 \| VPN]` apparaît |
| 8 | Apport de TI-LFA non démontré | 7 | Résultat inattendu | Même mesure avec et sans TI-LFA, pile de réparation non vue sur le fil |
| 9 | EVPN-VPWS, SRv6, SR-TE, BFD | — | Hors périmètre | Théorie uniquement |
| 10 | Écarts de configuration par rapport au guide | 0 à 5 | Adaptations | Voir la section 3 |

## 2. Écarts de maquette et d'outils

### 2.1 Taille de la maquette

La maquette est réduite par rapport au support : **3 PE et 3 P** au lieu de 4 PE et 3 P, **quatre sites clients et un serveur** au lieu de sept sites. Les index SR en découlent (PE1 à PE3 : 1 à 3, P1 à P3 : 11 à 13). Les conclusions de principe restent valables, mais les chiffres (nombre de sessions BGP, nombre de routes) ne sont pas ceux d'un réseau de la taille du support.

### 2.2 FRRouting au lieu d'IOS-XE

Les routeurs sont des conteneurs **FRRouting** et non des routeurs Cisco (images propriétaires, soumises à licence). La syntaxe change, pas les concepts : VRF, RD, RT, VPNv4, LDP, SR-MPLS et TI-LFA existent dans FRR.

### 2.3 Version de FRR

L'image `frrouting/frr:latest` installée fournit **FRR 8.4** (`FRRouting 8.4_git`), alors que la documentation citée par le guide est celle de la branche 10.6. Les fonctions de routage par segment (`segment-routing`) et de protection rapide (`fast-reroute ti-lfa`) sont marquées **expérimentales** par FRR. Dans les faits, les commandes du guide ont été acceptées par la version 8.4 (base SR visible avec `show ip ospf database segment-routing`, commande `fast-reroute ti-lfa` acceptée), mais le comportement n'a pas été comparé à celui de la version 10.6.

### 2.4 Plateforme

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu 24.04.5 LTS, noyau `7.0.0-44-generic` |
| GNS3 | 2.2.63, serveur local (sans GNS3 VM) |
| Docker | 29.1.3 |
| Plan de transfert | Noyau Linux de l'hôte, **en logiciel**, partagé par tous les conteneurs |

Le MPLS et le transfert des paquets sont assurés par le **noyau Linux** et non par du matériel dédié. Cela limite la comparaison avec un routeur de cœur d'opérateur (voir le laboratoire 7).

## 3. Écarts de configuration par rapport au guide

| Écart | Guide | Réalisé | Raison | Labo |
|---|---|---|---|---|
| Plateforme | GNS3 avec sa VM | Serveur GNS3 local sur Ubuntu 24.04, sans VM | Poste sous Ubuntu : le noyau de l'hôte fournit le MPLS | 0 |
| Fichier de modules MPLS | `modules-load.d` (écrit `modulesload.d` dans le PDF, à cause d'un retour à la ligne) | `/etc/modules-load.d/mpls.conf` | Coupure de ligne dans le PDF | 0 |
| `start_action` côté GW-BR | `start` des deux côtés | `start` sur GW-HQ, `none` sur GW-BR | Un seul initiateur : pas de négociations simultanées, exactement 4 messages IKE dans la capture | 1, 2 |
| Application des configurations FRR | `vtysh -f` pour tout | `vtysh -f` pour les interfaces et OSPF, puis saisie ligne à ligne (`vtysh -c ...` ou `vtysh <<'EOF'`) pour les blocs imbriqués | Le bloc `mpls ldp` était partiellement refusé depuis un fichier (voir 4.3) | 3 à 7 |
| MPLS sur les VRF | non prévu | `mpls-init.sh` relancé après la création des VRF | Précaution : les périphériques VRF n'existaient pas au premier lancement du script | 4, 5 |

## 4. Limites par laboratoire

### 4.1 Laboratoires 1 et 2 : IPsec, IKEv2, GRE

**Ce qui est démontré.** La négociation IKEv2 (4 messages : deux `IKE_SA_INIT`, deux `IKE_AUTH`), puis le trafic ESP illisible ; avant le tunnel, le ping entre les LAN privés échoue (0 réponse sur 5), après le tunnel il réussit (5 sur 5). Un paquet ESP fait 154 octets sur le fil (trame de 14 octets plus 140 octets d'IP) pour un paquet d'origine de 84 octets : surcoût de **56 octets**, conforme au calcul. Le GRE ajoute **24 octets** et transporte les Hello OSPF (capture A : tout est lisible), puis IPsec en mode transport ne laisse plus voir que de l'ESP (capture B).

**Limites.**

- **Authentification par clé partagée** (`auth = psk`, secret du laboratoire `Cle-TP-Seance04`) et non par certificats. Le guide indique que la diapositive 13 recommande des certificats dans `IKE_AUTH`. Acceptable pour un TP, non conforme à la recommandation.
- **Expériences facultatives non réalisées** : mauvaise clé partagée, traversée de NAT (UDP 500 vers UDP 4500), suite cryptographique obsolète (3des, md5, groupe 2).
- **DMVPN non réalisé** (extension du guide : `nhrpd` et strongSwan, qui demande des correctifs selon la documentation FRR). La comparaison avec le GRE à la main repose sur le calcul : 50 agences demandent 1 225 tunnels en maillage complet.

### 4.2 Laboratoire 3 : cœur OSPF et LDP

- **Les labels LDP ne sont pas stables.** Le label de PE3 via P2 valait 24 au laboratoire 3 et 17, vu depuis PE2, au laboratoire 5, probablement parce que les routeurs P avaient été redémarrés entre-temps. Les labels LDP relevés à des moments différents ne sont donc pas directement comparables.
- **Les labels LDP sont locaux à un lien** : 24 sur L2, aucun sur L5 (le label est retiré par P2 avant PE3, PHP). C'est la référence pour la comparaison avec SR-MPLS.

### 4.3 Laboratoire 3 : configuration LDP refusée depuis un fichier

Appliquée avec `vtysh -f`, la configuration LDP du guide a été **partiellement refusée** par FRR 8.4 : trois lignes (`address-family ipv4`, `discovery transport-address`, `exit-address-family`) ont affiché `Unknown command`. LDP n'avait alors aucune interface activée, et `show mpls ldp discovery`, `neighbor` et `binding` restaient vides. Saisies une à une dans `vtysh` (avec un `exit` après chaque `interface`), les mêmes lignes sont acceptées. La cause exacte du refus n'a pas été établie ; la solution retenue est de configurer LDP par des commandes `vtysh -c` séparées.

### 4.4 Laboratoire 4 : L3VPN

- **Le MPLS isole mais ne chiffre pas.** Le contenu des pings est lisible dans la capture, derrière les deux labels : un L3VPN seul ne protège pas la confidentialité (par exemple celle des données de santé de MedCentre). Il faudrait ajouter IPsec par-dessus.
- **Un RT d'export manquant suffit à couper un VPN.** Pendant le laboratoire, le ping de CE-M1 vers CE-M2 échouait alors que celui de CE-A1 vers CE-A2 réussissait : les routes de M2 partaient sans Route Target et PE1 ne les importait pas dans la VRF MEDC. La PE et la VRF exactes ne sont pas notées dans le compte rendu du laboratoire.
- **Reprise après redémarrage.** Le redémarrage des nœuds supprime le réglage MPLS, l'état des interfaces et les VRF Linux ; seules les configurations FRR sauvegardées avec `write memory` survivent (volume `/etc/frr`). Au début du laboratoire, P1, P2 et P3 n'étaient plus configurés, ce qui empêchait les sessions iBGP entre PE.

### 4.5 Laboratoire 5 : extranet et conflit sur `10.1.1.0/24`

**Écart avec le corrigé du support.** Le corrigé de la tâche 2 (variante 1 : les VRF clientes importent aussi `65010:999`) **ne prévoit pas** le cas où deux clients partagent une plage d'adresses et accèdent à la même VRF de service. Le conflit est une **analyse faite dans ce laboratoire**, pas un fait du support.

**Ce qui a été observé (variante 1).** La VRF SERVICES de PE2 reçoit deux routes pour `10.1.1.0/24` et n'en retient qu'une :

| Chemin | Origine | RT | Label VPN | Choisi |
|---|---|---|---|---|
| 1 | M1 (MedCentre) | `65010:200` | 17 | non |
| 2 | A1 (AgroCam) | `65010:100` | 16 | **oui** (« Nothing left to compare », aucun critère ne départage les deux chemins) |

La route installée pour `10.1.1.0/24` dans SERVICES utilise le label VPN 16, celui de la VRF AGRO. Les réponses du serveur vers `10.1.1.0/24` sont donc envoyées vers AgroCam :

| Test | Résultat |
|---|---|
| CE-A1 → `10.9.9.9` | 3 réponses sur 3 |
| CE-M1 → `10.9.9.9` | **0 réponse sur 3** |

Le choix du meilleur chemin ne relève d'aucune politique : il pourrait changer sans que la configuration change. Les réponses destinées à M1 sont envoyées au mauvais client.

**Correction (variante 2).** L'extranet est limité aux sites A2 et M2, dont les plages sont distinctes, grâce aux RT `65010:111` et `65010:211`. La table de SERVICES ne contient plus que `10.1.2.0/24` et `10.1.3.0/24` (avec les labels VPN 16 et 17), plus le serveur. **Prix : A1 et M1 n'ont plus accès au serveur.**

**Solutions non testées** pour servir tous les sites :

| Solution | Limite |
|---|---|
| Adresses uniques côté service (renuméroter) | Impossible si les clients gardent leur plan d'adressage privé |
| Traduction d'adresses (NAT) | Complexité et équipement supplémentaire |
| Une VRF de service par client | Multiplie les VRF et les raccordements du serveur |

**Autre limite : plusieurs chemins de même coût.** Entre PE3 et PE2, deux chemins de coût 20 existent (par P2 et par P3) : la capture du guide sur L4 peut rester vide pour les sites A2 et M2, qui peuvent passer par L6. Les deux captures (`lab5-L4.pcapng` et `lab5-L6.pcapng`) ont été conservées.

**Incident de test.** Un ping de CE-A2 vers `10.1.3.1` a d'abord réussi alors qu'AgroCam et MedCentre doivent être isolés. Cause : l'adresse `10.1.3.1/24` était aussi configurée sur `lo` de CE-A2, et un ping vers sa propre adresse réussit toujours. Ce n'était pas une fuite du VPN. Après correction, le ping échoue comme attendu. **Leçon :** vérifier l'adresse source et le chemin d'un test d'isolation (`ip -br addr`, `ip route get`).

### 4.6 Laboratoire 6 : SR-MPLS

**Ce qui est démontré.** Après la suppression de LDP, la base SR liste les six routeurs avec le SRGB `16000 - 23999` et leurs index. Le label de PE3 est **16003** sur tous les liens où il apparaît (16000 plus l'index 3), le label de PE1 est 16001, et le label VPN reste dans la pile : `[16003 | VPN]` sur L2, `[VPN]` seul sur L5 (PHP). Le cœur n'utilise plus qu'**un** protocole pour les labels de transport (OSPF).

**Limites.**

- **Pile `[16012 | 16003 | VPN]` non visible sur le fil.** La tâche 3 du support impose à PE1 cette pile pour joindre PE3 par P2. Seule la pile `[16003 | VPN]` est observée : 16012 désigne le voisin direct de PE1 et est retiré par PE1 lui-même (PHP), donc jamais envoyé sur L2. De plus, le chemin par P2 est déjà le plus court (coût 20 contre 50). **Forcer** ce chemin quand il n'est pas le plus court demande **SR-TE** (démon `pathd` de FRR), **non testé** ici.
- **Expérience du SRGB différent non concluante.** Donner à P2 le SRGB `17000 - 24999` devait faire passer le label entre PE1 et P2 de 16003 à **17003** (prédiction). Le label observé est resté **16003**. Le résultat n'a pas été expliqué. Causes possibles, à vérifier : le changement de SRGB n'était pas encore pris en compte au moment de la capture (`show ip ospf database segment-routing`, `show mpls table`), ou un comportement de la version 8.4, expérimentale. L'expérience n'a donc pas illustré la raison pour laquelle le support recommande le même SRGB partout.
- **Pas de coexistence de LDP et de SR.** LDP est supprimé avant d'activer SR : les deux n'ont pas été comparés en parallèle sur le même réseau.
- **SR-MPLS expérimental dans FRR**, dans une version plus ancienne que la documentation du guide.

### 4.7 Laboratoire 7 : TI-LFA

**Mesures.** Un ping toutes les 50 ms (600 paquets, environ 30 secondes) depuis CE-A1 vers CE-A2, avec coupure du lien L2 par `ip link set eth1 down` sur PE1 :

| Essai | Paquets perdus | Interruption estimée |
|---|---|---|
| Sans TI-LFA | 1 sur 600 (0,166 %) | environ 50 ms |
| Avec TI-LFA | 1 sur 600 (0,166 %) | environ 50 ms |

Les deux mesures sont **identiques**. Avec un ping toutes les 50 ms, un seul paquet perdu signifie une interruption entre 0 et 100 ms : la mesure ne peut pas distinguer 10 ms de 40 ms. L'ordre de grandeur est compatible avec les « quelques dizaines de millisecondes » de la diapositive 30, mais il **ne peut pas être attribué à TI-LFA**, puisque la mesure sans TI-LFA est la même. Les pertes avec le calcul d'OSPF ralenti (`timers throttle spf 1000 1000 1000`) n'ont pas été relevées dans ce dépôt.

**Ce qui est confirmé dans le plan de contrôle.** Sur PE1, `show ip route 10.0.0.3` montre le chemin principal par P2 et un **chemin de secours** (repéré par `b`) par P1 avec la pile de labels `16013/16003` :

```
Routing entry for 10.0.0.3/32
  Known via "ospf", distance 110, metric 131070, best
  * 172.16.2.2, via eth1, label 16003, weight 1, backup 0
      b 172.16.1.2, via eth0, label 16013/16003, weight 1
```

La pile de réparation prédite sur papier (`[16013 | 16003 | VPN]`) est donc bien celle que FRR calcule : P1 seul ne convient pas (son chemin vers PE3 repasse par PE1, coût 30 contre 40 par P3), P3 convient.

**Ce qui n'est pas démontré.**

- **Aucun paquet à trois labels** (`16013`, `16003`, VPN) n'a été vu dans les captures de L1 et L2, même après avoir ralenti OSPF. Seules les piles `[16003 | VPN]` apparaissent : sur L2 avant la coupure, sur L1 après la reconvergence.
- **Le secours ne paraît pas utilisé dans le plan de transfert.** Le journal du ping contient, au moment de la coupure, une ligne `From 192.168.11.1 icmp_seq=89 Destination Net Unreachable` : PE1 (192.168.11.1) a brièvement répondu qu'il n'avait pas de route. Ce comportement est cohérent avec l'hypothèse suivante, **non démontrée** : FRR calcule le secours, mais le noyau Linux ne sait pas l'utiliser. Le noyau n'affiche qu'un seul prochain saut pour `10.0.0.3` (`encap mpls 16003 via 172.16.1.2 dev eth0 proto ospf`), sans notion de secours : quand l'interface tombe, la route disparaît jusqu'à ce que FRR en reprogramme une.
- **Bascule en logiciel.** C'est FRR qui reprogramme le noyau. Un routeur de cœur d'opérateur installe le chemin de secours à l'avance dans son matériel de transfert et bascule en quelques millisecondes, sans attendre le plan de contrôle : cette comparaison n'est pas possible dans cette maquette.
- **Détection de panne.** `ip link set down` est détecté instantanément ; une vraie panne demanderait BFD (non testé). La fonction *Suspend* de GNS3 n'a pas été utilisée parce qu'elle ne teste pas TI-LFA.
- **Chemin imposé à MedCentre.** Le chemin par P2 vient des coûts OSPF : il est le même pour AgroCam et pour MedCentre, et ne résulte d'aucune politique propre à MedCentre (SR-TE non testé).

**Exigence de MedCentre (chemin par P2 et secours rapide).** Le chemin par P2 est respecté. Le secours rapide est **calculé mais non démontré** dans cette maquette.

## 5. Ce qui n'a pas été fait

| Élément | Statut |
|---|---|
| DMVPN (hub et spokes avec `nhrpd` et strongSwan) | Extension non réalisée |
| Traversée de NAT, certificats, suite cryptographique obsolète | Expériences facultatives non réalisées |
| SR-TE (`pathd`), chemin imposé | Non testé |
| BFD (détection rapide de panne) | Non testé |
| EVPN-VPWS | Théorie uniquement (voir [`comparaison.md`](comparaison.md)) |
| SRv6 | Théorie uniquement |
| Routeurs de cœur à transfert matériel | Hors périmètre |

## 6. Bilan par objectif du support

| Objectif | Atteint ? | Détail |
|---|---|---|
| 1. Expliquer IPsec et IKEv2 | Oui | Laboratoires 1 et 2 : négociation IKE, ESP illisible, GRE, OSPF dans le tunnel |
| 2. Concevoir un L3VPN avec VRF, RD et RT | Oui | Laboratoires 3 à 5 : plages identiques isolées, deux labels sur le fil, extranet et son conflit |
| 3. Comparer DMVPN, L3VPN et EVPN-VPWS | Par la rédaction | [`comparaison.md`](comparaison.md) s'appuie sur les mesures des laboratoires 1 à 5 ; DMVPN et EVPN-VPWS ne sont pas simulés |
| 4. Expliquer SR-MPLS et TI-LFA | SR-MPLS : oui. TI-LFA : en partie | Labels SR observés ; chemin de secours confirmé dans FRR, mais apport de TI-LFA **non démontré** sur le fil |
