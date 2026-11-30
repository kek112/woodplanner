const werkbankJson = r'''{
  "format": 1,
  "id": "werkbank",
  "name": "Werkbank",
  "version": 1,
  "description": "Werkbank aus Kantholz-Gestell mit Arbeitsplatte und optionaler unterer Ablage.",
  "parameters": [
    { "key": "L", "label": "Länge", "type": "length", "default": 1800, "min": 600, "max": 3000 },
    { "key": "B", "label": "Breite", "type": "length", "default": 700, "min": 400, "max": 1200 },
    { "key": "H", "label": "Höhe", "type": "length", "default": 900, "min": 600, "max": 1100 },
    { "key": "q", "label": "Kantholz", "type": "material", "kind": "kantholz", "default": "kantholz-70" },
    { "key": "p", "label": "Arbeitsplatte", "type": "material", "kind": "platte", "default": "leimholz-27" },
    { "key": "ue", "label": "Überstand der Platte", "type": "length", "default": 50, "min": 0, "max": 200 },
    { "key": "ablage", "label": "Ablage unten", "type": "bool", "default": true },
    { "key": "zu", "label": "Höhe untere Zarge", "type": "length", "default": 150, "min": 50, "max": 400 }
  ],
  "joinTypes": ["schrauben", "duebel"],
  "derived": {
    "lz": "L - 2*ue - 2*q",
    "qz": "B - 2*ue - 2*q"
  },
  "parts": [
    { "name": "Bein", "count": "4", "length": "H - p", "material": "q", "pos": { "x": "ue + (i - 2*floor(i/2)) * (L - 2*ue - q)", "y": "0", "z": "ue + floor(i/2) * (B - 2*ue - q)" }, "orient": "yxz" },
    { "name": "Längszarge oben", "count": "2", "length": "lz", "material": "q", "pos": { "x": "ue + q", "y": "H - p - q", "z": "ue + i * (B - 2*ue - q)" }, "orient": "xyz" },
    { "name": "Querzarge oben", "count": "2", "length": "qz", "material": "q", "pos": { "x": "ue + i * (L - 2*ue - q)", "y": "H - p - q", "z": "ue + q" }, "orient": "zyx" },
    { "name": "Längszarge unten", "count": "2", "length": "lz", "material": "q", "when": "ablage", "pos": { "x": "ue + q", "y": "zu", "z": "ue + i * (B - 2*ue - q)" }, "orient": "xyz" },
    { "name": "Querzarge unten", "count": "2", "length": "qz", "material": "q", "when": "ablage", "pos": { "x": "ue + i * (L - 2*ue - q)", "y": "zu", "z": "ue + q" }, "orient": "zyx" },
    { "name": "Arbeitsplatte", "count": "1", "length": "L", "width": "B", "material": "p", "pos": { "x": "0", "y": "H - p", "z": "0" }, "orient": "xzy" },
    {
      "name": "Ablageplatte",
      "count": "1",
      "length": "L - 2*ue",
      "width": "B - 2*ue",
      "material": "multiplex-18",
      "note": "an den Beinen ausklinken",
      "when": "ablage",
      "pos": { "x": "ue", "y": "zu + q", "z": "ue" },
      "orient": "xzy"
    }
  ],
  "joints": [
    { "name": "Längszarge oben an Bein", "parts": ["Bein", "Längszarge oben"], "join": "chosen", "stock": "kantholz", "thickness": "q" },
    { "name": "Querzarge oben an Bein", "parts": ["Bein", "Querzarge oben"], "join": "chosen", "stock": "kantholz", "thickness": "q" },
    { "name": "Längszarge unten an Bein", "parts": ["Bein", "Längszarge unten"], "join": "chosen", "stock": "kantholz", "thickness": "q", "when": "ablage" },
    { "name": "Querzarge unten an Bein", "parts": ["Bein", "Querzarge unten"], "join": "chosen", "stock": "kantholz", "thickness": "q", "when": "ablage" },
    {
      "name": "Ablage auf Längszarge",
      "parts": ["Ablageplatte", "Längszarge unten"],
      "join": { "consumable": "Schraube 4 × 40", "spacing": 300 },
      "when": "ablage"
    },
    {
      "name": "Ablage auf Querzarge",
      "parts": ["Ablageplatte", "Querzarge unten"],
      "join": { "consumable": "Schraube 4 × 40", "spacing": 300 },
      "when": "ablage"
    }
  ],
  "consumables": [
    { "name": "Stahlwinkel mit Langloch", "count": "8" },
    { "name": "Schraube 4 × 20", "count": "32" }
  ],
  "tools": [],
  "warnings": [
    { "when": "lz <= 0 or qz <= 0", "text": "Gestell zu klein für Kantholz und Überstand" }
  ],
  "notes": [
    { "text": "Untere Zarge auf der eingestellten Höhe montieren", "when": "ablage" },
    { "text": "Platte mit Langlochwinkeln befestigen, damit das Holz arbeiten kann" }
  ],
  "example": {
    "inputs": { "L": 1800, "B": 700, "H": 900, "q": "kantholz-70", "p": "leimholz-27", "ue": 50, "ablage": true, "zu": 150 },
    "expectedParts": [
      { "name": "Bein", "count": 4, "length": 873, "width": 70, "thickness": 70 },
      { "name": "Längszarge oben", "count": 2, "length": 1560, "width": 70, "thickness": 70 },
      { "name": "Querzarge oben", "count": 2, "length": 460, "width": 70, "thickness": 70 },
      { "name": "Längszarge unten", "count": 2, "length": 1560, "width": 70, "thickness": 70 },
      { "name": "Querzarge unten", "count": 2, "length": 460, "width": 70, "thickness": 70 },
      { "name": "Arbeitsplatte", "count": 1, "length": 1800, "width": 700, "thickness": 27 },
      { "name": "Ablageplatte", "count": 1, "length": 1700, "width": 600, "thickness": 18 }
    ]
  }
}
''';
