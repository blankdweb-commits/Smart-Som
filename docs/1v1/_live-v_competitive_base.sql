[
  {
    "relname": "v_competitive_base",
    "reloptions": null,
    "def": " SELECT id AS user_id,\n    smart_coins AS sc_balance,\n    _competitive_partials(id) AS parts\n   FROM profiles p;"
  }
]