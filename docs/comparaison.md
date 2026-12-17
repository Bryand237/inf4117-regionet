# Comparaison de DMVPN, L3VPN et EVPN-VPWS

Ce document répond à l'objectif 3 du support : **comparer DMVPN, L3VPN et EVPN-VPWS selon le besoin**. Les laboratoires fournissent des mesures et des observations ; la comparaison elle-même est rédigée ici.

Les trois technologies n'ont pas le même statut dans ce projet :

| Technologie | Statut dans le projet | Ce qui a été observé |
|---|---|---|
| **DMVPN** | Extension non réalisée | Les briques sont observées séparément : GRE et IPsec (laboratoires 1 et 2). NHRP et mGRE n'ont pas été simulés |
| **L3VPN** (MPLS, MP-BGP) | Réalisé | Laboratoires 3 à 6 : VRF, RD, RT, deux labels sur le fil, extranet |
| **EVPN-VPWS** | Théorie uniquement | Rien n'a été simulé : l'analyse s'appuie sur le support et les RFC |

Les mesures citées ci-dessous viennent des laboratoires du dépôt ([`labs/`](../labs/)). Les points théoriques sont signalés comme tels.

## 1. Les trois technologies en bref

**DMVPN** (*Dynamic Multipoint VPN*) est un VPN **construit par le client** au-dessus de n'importe quel réseau IP, Internet compris. Il combine des tunnels **GRE multipoint** (mGRE), le protocole **NHRP** (*Next Hop Resolution Protocol*, qui fait office d'annuaire entre adresses du tunnel et adresses publiques) et **IPsec** pour le chiffrement. Chaque agence (*spoke*) ne configure qu'un tunnel vers le site central (*hub*) ; les tunnels directs entre agences sont créés **à la demande**, quand du trafic le justifie.

**L3VPN** (RFC 4364, « BGP/MPLS IP VPNs ») est un VPN **fourni par l'opérateur** sur son cœur MPLS. Chaque client a une **VRF** sur les routeurs de bordure (PE). Les routes des clients sont échangées entre PE par **MP-BGP (VPNv4)** : le **RD** rend les préfixes uniques, le **RT** décide quelle VRF importe quelle route. Les paquets traversent le cœur avec un label de transport et un label VPN.

**EVPN-VPWS** (RFC 7432 et RFC 8214) fournit un **circuit Ethernet point à point** (*pseudowire*, couche 2) entre deux sites. Le plan de contrôle est **BGP EVPN** : chaque extrémité annonce un identifiant de service, sans apprentissage d'adresses MAC. Le plan de données est en général MPLS (ou segment routing).

## 2. Ce que les laboratoires ont mesuré

| Mesure | Valeur | Labo | Technologie concernée |
|---|---|---|---|
| Surcoût d'un paquet ESP en mode tunnel (AES-256-GCM) | **56 octets** (ping de 84 octets, paquet ESP de 140 octets, trame de 154 octets) | 1 | IPsec (DMVPN en dépend) |
| Surcoût du GRE | **24 octets** (en-tête IP de 20 plus en-tête GRE de 4) | 2 | GRE (DMVPN) |
| Surcoût de deux labels MPLS | **8 octets** (requête de 106 octets : 14 d'Ethernet, 8 de labels, 84 de paquet d'origine ; réponse de 102 octets avec un seul label) | 4, 6, 7 | L3VPN |
| Tunnels GRE pour 50 agences en maillage complet | 50 × 49 / 2 = **1 225** | 2 | Maillage de tunnels à la main |
| Contenu lisible sur le lien | GRE seul : lisible (Hello OSPF visible). IPsec : illisible (ESP). L3VPN : **lisible** derrière les labels | 1, 2, 4 | Les trois |
| Isolation de deux clients avec la même plage `10.1.1.0/24` | Réussie (A1 et M1 isolés, pings croisés en échec) | 4 | L3VPN |
| Accès à un service commun avec des plages en conflit | Un seul des deux clients reçoit les réponses | 5 | L3VPN (extranet) |
| Multicast OSPF | Ne passe pas dans le tunnel IPsec seul (pas d'interface, adresses hors des *traffic selectors*) ; passe dans GRE | 2 | IPsec, GRE |

## 3. Comparaison par critère

| Critère | DMVPN | L3VPN | EVPN-VPWS |
|---|---|---|---|
| **Qui le construit et l'exploite** | Le client (ou son intégrateur), sur ses propres routeurs | L'opérateur, qui vend le service | L'opérateur, qui fournit un circuit |
| **Réseau de transport** | N'importe quel réseau IP, dont Internet | Cœur MPLS de l'opérateur | Cœur MPLS ou SR de l'opérateur (théorie) |
| **Ce qui est transporté** | Paquets IP (couche 3) | Paquets IP (couche 3) du client, routés par l'opérateur | Trames Ethernet (couche 2), point à point (théorie) |
| **Confidentialité** | **Oui** : IPsec chiffre le trafic (laboratoires 1 et 2) | **Non** : isolation, pas de chiffrement ; contenu lisible dans le cœur (laboratoire 4) | Non (isolation seulement) (théorie) |
| **Isolation entre clients** | Par les tunnels et les adresses du client | Par les VRF, RD et RT ; **plages d'adresses identiques possibles** (laboratoire 4) | Par le service point à point (théorie) |
| **Passage à l'échelle** | Un tunnel par agence vers le hub ; tunnels directs à la demande, donc pas de maillage complet à configurer (1 225 tunnels pour 50 agences à la main) | Un raccordement PE—CE et une VRF par site ; le cœur ne connaît pas les routes des clients | Un service par paire de sites : un maillage complet de circuits demande n(n − 1) / 2 services (théorie) |
| **Routage et multicast** | Protocoles de routage dynamiques dans les tunnels (GRE transporte le multicast, laboratoire 2) | Le client fait du routage (ici eBGP) avec son PE ; le L3VPN route côté opérateur | Pas de routage côté opérateur : le circuit est transparent (théorie) |
| **Surcoût par paquet** | 24 octets (GRE) plus environ 40 octets (ESP en mode transport) | 8 octets (deux labels) | Même ordre qu'en L3VPN : label de transport plus label de service (théorie) |
| **Configuration par site** | Faible : un tunnel vers le hub, le reste est dynamique | Moyenne : VRF, RD, RT, session PE—CE ; RT d'export à ne pas oublier (laboratoire 4) | Moyenne : un identifiant de service par extrémité (théorie) |
| **Service commun entre clients** | À construire à la main | **Extranet** par les RT, avec le piège des plages en conflit (laboratoire 5) | Non adapté |
| **Résilience** | Dépend du hub (point de défaillance unique sans second hub) et des protocoles de routage | Dépend du cœur : OSPF, LDP ou SR, protection rapide possible (laboratoire 7, non démontrée ici) | Convergence rapide par retrait de routes BGP et accès multi-rattachés (théorie) |
| **Cas d'usage typique** | Relier de nombreuses agences en passant par Internet | Réseau privé multi-sites fourni par un opérateur | Circuit Ethernet transparent entre deux sites |

## 4. Choisir selon le besoin

| Besoin | Choix | Pourquoi | Limite |
|---|---|---|---|
| Relier de nombreuses agences à bas coût, en passant par Internet, avec chiffrement | **DMVPN** | Les tunnels directs entre agences se créent à la demande, IPsec chiffre. Pas besoin de réseau opérateur dédié | Dépend du hub, performances limitées par Internet, configuration à gérer par le client |
| Réseau privé multi-sites exploité par un opérateur, avec plages d'adresses qui se recouvrent, accès à un service commun et protection rapide | **L3VPN** | Isolation par VRF, RD et RT ; extranet par les RT ; transport SR avec protection TI-LFA | Pas de chiffrement ; dépend de l'opérateur ; extranet fragile si les plages se chevauchent |
| Circuit Ethernet point à point transparent entre deux sites (protocole non IP, VLAN, équipement ancien) | **EVPN-VPWS** | Transport de trames de couche 2, sans routage côté opérateur | Point à point seulement : beaucoup de circuits pour beaucoup de sites |
| Données sensibles sur un réseau d'opérateur | **L3VPN plus IPsec** entre les sites | Le MPLS isole mais ne chiffre pas : IPsec protège le contenu (laboratoires 1, 2 et 4) | Surcoût et gestion des clés (ou certificats) |

## 5. Application au cas RégioNet

- **AgroCam et MedCentre** sont des clients d'un opérateur, avec une plage d'adresses commune (`10.1.1.0/24`) et un serveur de mise à jour commun : c'est un cas de **L3VPN**. Le laboratoire 4 démontre l'isolation ; le laboratoire 5 montre que l'extranet fonctionne pour les sites aux plages distinctes (A2 et M2), mais pas pour A1 et M1.
- **MedCentre** manipule des données de santé. Le L3VPN ne chiffre pas : un chiffrement IPsec de site à site est à envisager par-dessus.
- **L'exigence de chemin par P2 et de secours rapide** relève du transport (SR-MPLS et TI-LFA), pas de la technologie de VPN. Dans la maquette, le chemin par P2 vient des coûts OSPF, et le secours rapide n'est pas démontré (voir [`limites.md`](limites.md)).
- **DMVPN** conviendrait à une entreprise qui relierait ses agences par Internet sans passer par l'opérateur (partie A du scénario, dont le laboratoire 2 reproduit les briques).
- **EVPN-VPWS** ne s'imposerait que si un client demandait un circuit Ethernet transparent entre deux sites.

## 6. Limites de cette comparaison

- **DMVPN et EVPN-VPWS n'ont pas été simulés.** Les lignes qui les concernent s'appuient sur le support de cours et les RFC ; les cases marquées « théorie » ne reposent sur aucune mesure du projet.
- **Les mesures viennent d'une maquette logicielle** (noyau Linux, FRR 8.4), pas d'équipements d'opérateur.
- **Les références aux diapositives sont à vérifier** : DMVPN `<diapositives 14 à 17>`, L3VPN `<diapositives 19 à 23>`, EVPN-VPWS `<diapositives du support sur EVPN-VPWS>`.

## 7. Références

- RFC 4364 : BGP/MPLS IP Virtual Private Networks (VPN)
- RFC 7432 : BGP MPLS-Based Ethernet VPN
- RFC 8214 : Virtual Private Wire Service Support in Ethernet VPN
- RFC 2784 : Generic Routing Encapsulation (GRE)
- RFC 2332 : NBMA Next Hop Resolution Protocol (NHRP)
- RFC 4301 et RFC 4303 : architecture IPsec et ESP
- RFC 7296 : Internet Key Exchange Protocol Version 2 (IKEv2)
- Support de cours : « INF4117 Séance 04 : VPN overlay et routage par segment », Pr. Aminou Halidou, ENSPY
- Guide du cas pratique « Simuler les VPN de RégioNet » (3 décembre 2026)
