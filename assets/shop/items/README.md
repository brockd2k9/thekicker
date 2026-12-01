# Shop item pictures

One PNG per lifestyle shop item (`data/shop/items.json`), named by its id:
`res://assets/shop/items/<id>.png` (e.g. `lambo.png`). The Shop shows the
picture as a banner across the top of the item card (about 600 x 120 on a
portrait phone, scaled to fit, keeping its aspect) and as a 72 x 72 thumbnail
on My Stuff, so a wide picture with the subject centered works best.

Until a picture exists the Shop draws a placeholder: the category's icon and
the item's name. Ids: run `python3 -c "import json; print('\n'.join(i['id'] for i in json.load(open('data/shop/items.json'))['items']))"`.
