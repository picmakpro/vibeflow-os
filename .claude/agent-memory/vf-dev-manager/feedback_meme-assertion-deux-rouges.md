---
name: meme-assertion-deux-rouges
description: un même nom d'assertion flaky peut cacher deux rouges distincts ; comparer la valeur OBTENUE du rouge réel avant d'accepter un correctif (PR2.6b, release v2.77.0)
metadata:
  type: feedback
---

Avant d'accepter un correctif de rouge intermittent, exiger la valeur obtenue du rouge observé au rejeu calme et la comparer à la signature que le correctif vise.

**Why:** release v2.77.0 (2026-12-05) : PR2.6b a été « durcie » contre `[[true,2],true,…]` (vu une fois sous charge extrême par le worker), alors que le rouge réel du rejeu calme était `[[true,2],false,0]` — pile vidée par un seuil d'horloge de 300 ms dans le produit. CHANGELOG et BACKLOG ont décrit le mauvais mécanisme jusqu'à ce que le journal du rejeu soit lu ; la cause réelle (défaut produit) n'est sortie que par un mutant de blocage du fil (8/8, signature exacte).

**How to apply:** dans tout mandat de correction d'un flaky, citer le attendu/obtenu exact du rouge à solder ; quand un worker ne reproduit pas, demander une injection qui reproduit la signature exacte plutôt qu'un durcissement « plausible » ; exiger ensuite un témoin permanent qui rougit sur l'ancien code ([[preuve-du-chemin-heureux-ne-couvre-pas-l-echec]]).
