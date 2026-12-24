extends 'res://tests/writ_court.gd'
## Repeat the complete chain, including area generation and save/reload,
## on a different seed. Same success marker, independent test log.
func run():
	campaign_seed=42
	await super.run()
