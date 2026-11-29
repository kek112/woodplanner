const sideboardJson = r'''{
  "format": 1,
  "id": "sideboard",
  "name": "Sideboard",
  "version": 1,
  "description": "Niedriger Schrank mit Türen, Fachböden und optionalem Sockel.",
  "parameters": [
    {
      "key": "B",
      "label": "Breite",
      "type": "length",
      "default": 1600,
      "min": 200,
      "max": 3000
    },
    {
      "key": "H",
      "label": "Höhe",
      "type": "length",
      "default": 800,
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
      "default": 2,
      "options": [
        0,
        1,
        2
      ]
    },
    {
      "key": "anschlag",
      "label": "Türanschlag (bei 1 Tür)",
      "type": "choice",
      "default": 0,
      "options": [
        0,
        1
      ],
      "labels": [
        "links",
        "rechts"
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
      "material": "s",
      "pos": {
        "x": "i * (B - s)",
        "y": "sockel",
        "z": "0"
      },
      "orient": "yzx"
    },
    {
      "name": "Boden/Deckel",
      "count": "2",
      "length": "innenB",
      "width": "T",
      "material": "s",
      "pos": {
        "x": "s",
        "y": "sockel + i * (hk - s)",
        "z": "0"
      },
      "orient": "xzy"
    },
    {
      "name": "Fachboden",
      "count": "n",
      "length": "innenB - 2",
      "width": "T - 20",
      "material": "s",
      "when": "n > 0",
      "pos": {
        "x": "s + 1",
        "y": "sockel + s + (i + 1) * (hk - 2*s - n*s) / (n + 1) + i * s",
        "z": "0"
      },
      "orient": "xzy"
    },
    {
      "name": "Rückwand",
      "count": "1",
      "length": "hk",
      "width": "B",
      "material": "r",
      "pos": {
        "x": "0",
        "y": "sockel",
        "z": "-r"
      },
      "orient": "yxz"
    },
    {
      "name": "Tür",
      "count": "1",
      "length": "th",
      "width": "B - 4",
      "material": "s",
      "when": "tueren == 1",
      "pos": {
        "x": "2",
        "y": "sockel + 2",
        "z": "T"
      },
      "orient": "yxz",
      "hinges": {
        "count": "topf",
        "side": "if(tueren == 1, anschlag, i)",
        "mount": "Seitenwand"
      }
    },
    {
      "name": "Tür",
      "count": "2",
      "length": "th",
      "width": "floor((B - 7) / 2)",
      "material": "s",
      "when": "tueren == 2",
      "pos": {
        "x": "2 + i * (floor((B - 7) / 2) + 3)",
        "y": "sockel + 2",
        "z": "T"
      },
      "orient": "yxz",
      "hinges": {
        "count": "topf",
        "side": "if(tueren == 1, anschlag, i)",
        "mount": "Seitenwand"
      }
    },
    {
      "name": "Sockelblende vorn/hinten",
      "count": "2",
      "length": "B",
      "width": "sockel",
      "material": "s",
      "when": "sockel > 0",
      "pos": {
        "x": "0",
        "y": "0",
        "z": "i * (T - s)"
      },
      "orient": "xyz"
    },
    {
      "name": "Sockelblende seitlich",
      "count": "2",
      "length": "T - 2*s",
      "width": "sockel",
      "material": "s",
      "when": "sockel > 0",
      "pos": {
        "x": "i * (B - s)",
        "y": "0",
        "z": "s"
      },
      "orient": "zyx"
    }
  ],
  "joints": [
    {
      "name": "Boden/Deckel an Seitenwand",
      "parts": [
        "Seitenwand",
        "Boden/Deckel"
      ],
      "join": "chosen",
      "stock": "platte",
      "thickness": "s"
    },
    {
      "name": "Sockelecken",
      "parts": [
        "Sockelblende vorn/hinten",
        "Sockelblende seitlich"
      ],
      "join": "chosen",
      "stock": "platte",
      "thickness": "s",
      "when": "sockel > 0"
    },
    {
      "name": "Rückwand an Seitenwand",
      "parts": [
        "Rückwand",
        "Seitenwand"
      ],
      "join": {
        "consumable": "Schraube 3 × 16",
        "spacing": 150
      }
    },
    {
      "name": "Rückwand an Boden/Deckel",
      "parts": [
        "Rückwand",
        "Boden/Deckel"
      ],
      "join": {
        "consumable": "Schraube 3 × 16",
        "spacing": 150
      }
    },
    {
      "name": "Sockel an Boden",
      "parts": [
        "Sockelblende vorn/hinten",
        "Boden/Deckel"
      ],
      "join": {
        "consumable": "Schraube 4 × 30",
        "spacing": 300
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
      "B": 1600,
      "H": 800,
      "T": 400,
      "n": 1,
      "tueren": 2,
      "sockel": 0,
      "s": "multiplex-18",
      "r": "hdf-3"
    },
    "expectedParts": [
      {
        "name": "Seitenwand",
        "count": 2,
        "length": 800,
        "width": 400,
        "thickness": 18
      },
      {
        "name": "Boden/Deckel",
        "count": 2,
        "length": 1564,
        "width": 400,
        "thickness": 18
      },
      {
        "name": "Fachboden",
        "count": 1,
        "length": 1562,
        "width": 380,
        "thickness": 18
      },
      {
        "name": "Rückwand",
        "count": 1,
        "length": 800,
        "width": 1600,
        "thickness": 3
      },
      {
        "name": "Tür",
        "count": 2,
        "length": 796,
        "width": 796,
        "thickness": 18
      }
    ]
  }
}
''';
