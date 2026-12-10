const heroes = require('./heroes.json');

exports.getMarvelHeroes = (req, res) => {
  const superhero = (req.body && req.body.superhero) || req.query.superhero;
  if (typeof superhero !== 'string' || !superhero.trim()) {
    return res.status(400).json({ error: 'Send JSON like {"superhero":"spider"}' });
  }
  const term = superhero.toLowerCase();
  res.json(
    heroes.filter(
      (hero) => hero.publisher === 'Marvel Comics' && hero.superhero.toLowerCase().includes(term)
    )
  );
};
