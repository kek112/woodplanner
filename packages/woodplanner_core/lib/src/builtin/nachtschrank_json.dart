const nachtschrankJson = r'''{
  "format": 1,
  "id": "nachtschrank",
  "name": "Nachtschrank",
  "version": 1,
  "description": "Kleiner Schrank mit einer Tür und einem Fachboden.",
  "parameters": [
    {
      "key": "B",
      "label": "Breite",
      "type": "length",
      "default": 450,
      "min": 200,
      "max": 3000
    },
    {
      "key": "H",
      "label": "Höhe",
      "type": "length",
      "default": 550,
      "min": 200,
      "max": 2400
    },
    {
      "key": "T",
      "label": "Tiefe",
      "type": "length",
      "default": 400,
      "min": 150,
      "max": 800
    },
    {
      "key": "n",
      "label": "Fachböden",
      "type": "int",
      "default": 1,
      "min": 0,
      "max": 6
    },
    {
      "key": "tueren",
      "label": "Türen",
      "type": "choice",
      "default": 1,
      "options": [
        0,
        1,
        2
      ]
    },
    {
      "key": "sockel",
      "label": "Sockelhöhe",
      "type": "length",
      "default": 0,
      "min": 0,
      "max": 200
    },
    {
      "key": "s",
      "label": "Material",
      "type": "material",
      "kind": "platte",
      "default": "multiplex-18"
    },
    {
      "key": "r",
      "label": "Rückwand",
      "type": "material",
      "kind": "rueckwand",
      "default": "hdf-3"
    }
  ],
  "joinTypes": [
    "schrauben",
    "taschenloch",
    "duebel"
  ],
  "derived": {
    "hk": "H - sockel",
    "innenB": "B - 2*s",
    "th": "hk - 4",
    "topf": "if(th <= 900, 2, if(th <= 1600, 3, 4))"
  },
  "parts": [
    {
      "name": "Seitenwand",
      "count": "2",
      "length": "hk",
      "width": "T",
      "material": "s"
    },
    {
      "name": "Boden/Deckel",
      "count": "2",
      "length": "innenB",
      "width": "T",
      "material": "s"
    },
    {
      "name": "Fachboden",
      "count": "n",
      "length": "innenB - 2",
      "width": "T - 20",
      "material": "s",
      "when": "n > 0"
    },
    {
      "name": "Rückwand",
      "count": "1",
      "length": "hk",
      "width": "B",
      "material": "r"
    },
    {
      "name": "Tür",
      "count": "1",
      "length": "th",
      "width": "B - 4",
      "material": "s",
      "when": "tueren == 1"
    },
    {
      "name": "Tür",
      "count": "2",
      "length": "th",
      "width": "floor((B - 7) / 2)",
      "material": "s",
      "when": "tueren == 2"
    },
    {
      "name": "Sockelblende vorn/hinten",
      "count": "2",
      "length": "B",
      "width": "sockel",
      "material": "s",
      "when": "sockel > 0"
    },
    {
      "name": "Sockelblende seitlich",
      "count": "2",
      "length": "T - 2*s",
      "width": "sockel",
      "material": "s",
      "when": "sockel > 0"
    }
  ],
  "joints": [
    {
      "name": "Boden/Deckel an Seitenwand",
      "count": "4",
      "length": "T",
      "join": "chosen",
      "stock": "platte",
      "thickness": "s"
    },
    {
      "name": "Sockelecken",
      "count": "4",
      "length": "sockel",
      "join": "chosen",
      "stock": "platte",
      "thickness": "s",
      "when": "sockel > 0"
    },
    {
      "name": "Rückwand",
      "count": "1",
      "length": "2*hk + 2*B",
      "join": {
        "consumable": "Schraube 3 × 16",
        "spacing": 150
      }
    },
    {
      "name": "Sockel an Boden",
      "count": "1",
      "length": "1",
      "join": {
        "consumable": "Schraube 4 × 30",
        "perJoint": 8
      },
      "when": "sockel > 0"
    }
  ],
  "consumables": [
    {
      "name": "Bodenträger",
      "count": "4*n"
    },
    {
      "name": "Topfband mit Montageplatte",
      "count": "tueren*topf"
    },
    {
      "name": "Schraube 3,5 × 16",
      "count": "tueren*topf*4"
    },
    {
      "name": "Griff",
      "count": "tueren"
    }
  ],
  "tools": [
    {
      "id": "forstner-35",
      "when": "tueren > 0"
    },
    {
      "id": "bohrer-5",
      "when": "n > 0"
    },
    {
      "id": "lochreihenschablone",
      "when": "n > 0"
    }
  ],
  "warnings": [
    {
      "when": "hk <= 2*s",
      "text": "Höhe abzüglich Sockel ist zu klein"
    },
    {
      "when": "innenB <= 0",
      "text": "Breite zu klein für die Materialstärke"
    },
    {
      "when": "n > 0 and (hk - 2*s - n*s) / (n + 1) < 100",
      "text": "Fachabstand unter 100 mm"
    },
    {
      "when": "join_duebel and s < 12",
      "text": "Platte zu dünn für Dübel"
    }
  ],
  "notes": [
    {
      "text": "Gesamttiefe = T + Rückwandstärke (Rückwand aufgesetzt)"
    }
  ],
  "example": {
    "inputs": {
      "B": 450,
      "H": 550,
      "T": 400,
      "n": 1,
      "tueren": 1,
      "sockel": 0,
      "s": "multiplex-18",
      "r": "hdf-3"
    },
    "expectedParts": [
      {
        "name": "Seitenwand",
        "count": 2,
        "length": 550,
        "width": 400,
        "thickness": 18
      },
      {
        "name": "Boden/Deckel",
        "count": 2,
        "length": 414,
        "width": 400,
        "thickness": 18
      },
      {
        "name": "Fachboden",
        "count": 1,
        "length": 412,
        "width": 380,
        "thickness": 18
      },
      {
        "name": "Rückwand",
        "count": 1,
        "length": 550,
        "width": 450,
        "thickness": 3
      },
      {
        "name": "Tür",
        "count": 1,
        "length": 546,
        "width": 446,
        "thickness": 18
      }
    ]
  }
}
''';
