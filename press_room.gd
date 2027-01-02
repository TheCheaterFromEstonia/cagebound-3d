extends RefCounted

# Topic, measured answer, provocative answer, technical answer.
const QUESTIONS=[
	["Where does {foe} give you trouble?","The opening minute. I need to settle in.","Only at the weigh-in.","The first entry. I'll angle out before the second."],
	["What's changed at {gym}?","A lot more rounds with fresh partners.","We had to bring in two people to keep up.","{coach} cut out the wasted movement."],
	["What did you see on tape?","Patience. I respect that.","Someone who hates getting backed up.","A slow reset after the rear hand."],
	["How do you handle the {league} crowd?","I listen for my corner.","They'll be chanting my name.","Breathe on the break and check the clock."],
	["What do you expect at the opening bell?","A little feeling out.","I'm taking the center before {foe} can blink.","A jab battle. My lead foot has to get there first."],
	["Who controls the pace?","We'll find out when the cage closes.","I do. There's no plan B for {foe}.","I can slow it down in the clinch."],
	["What's the best advice from {coach}?","Trust my preparation.","Don't let the judges touch this one.","Finish every exchange with an exit."],
	["What should the other {class} fighters watch for?","How I handle a rough minute.","An empty spot above me in the rankings.","The change of level after the jab."],
	["At {height} cm, where do you want to fight?","Wherever I can get comfortable.","Close enough to hear {foe} panic.","Just outside the lead hand."],
	["What's a win worth to you?","It keeps the lights on at home.","More than the {purse} on the contract.","A chance to test my game against the next rank."],
	["What if it goes to the judges?","I'll make every minute count.","They're getting a night off.","Clear damage first. Control if the opening is there."],
	["What if {foe} wrestles?","We prepared for that.","That's a long way to go for a hug.","Hips back, fight for the underhook, circle out."],
	["Any message for {foe}?","Let's give the fans a good fight.","Enjoy the walkout. That's your moment.","Bring a second game plan."],
	["Who wins in the pocket?","I won't trade just to prove a point.","Ask {foe} after the first hook.","Short hooks, tight elbows, chin tucked."],
	["A {style} across the cage. What matters most?","Staying composed.","Making that style look outdated.","Taking away the first option."],
	["How will you spend your purse?","Pay my team first.","A bigger shelf for the belts.","Another camp at {gym}."],
	["How did the weight cut go?","The team managed it well.","I had room for dessert.","We tracked hydration all week."],
	["Are you looking for a finish?","I'll take it if it comes.","{foe} won't see the final bell.","I won't chase it and burn my arms out."],
	["What separates you from {foe}?","My corner knows me inside out.","One of us is here for a paycheck.","The transitions between striking and wrestling."],
	["Who do you want after this?","One opponent at a time.","Whoever is ducking me.","Someone who can test my ground game."],
	["How much does this belt mean?","It's for everyone at {gym}.","It already has my name on it.","A title takes discipline in the late rounds."],
	["You called out {foe}. Is this personal?","The rivalry stays in the cage.","I've been waiting for this all camp.","I chose this matchup because I know the openings."],
	["Only two weeks to get ready. Why take it?","I was already training.","Two weeks more than I need.","We focused on one clean entry."],
	["A guaranteed title shot on the line. Nervous?","Of course. That means I care.","The champion should be nervous.","We've rehearsed the last minute of every round."],
	["This isn't your first meeting. What changes?","I expect a different fight.","{foe} knows exactly how hard I hit.","I switched the order of my combinations."],
	["What does your first walkout feel like?","My family is more nervous than I am.","I've been headlining this card in my sleep.","Stay loose until the first touch of gloves."],
	["How do you keep this streak going?","Start every camp from zero.","Find someone who can stop me.","Look for the holes even after a win."]]

static func prepare(c):
	var d=c.d
	var match_info=d.contract
	var topics=[]
	if match_info.belt: topics.append(20)
	if c.rival_id()==match_info.id: topics.append(21)
	if match_info.weeks==2: topics.append(22)
	if match_info.eliminator: topics.append(23)
	if d.roster[match_info.id].series!=[0,0,0]: topics.append(24)
	if c.wins+c.losses+c.draws==0: topics.append(25)
	if c.win_streak>=2: topics.append(26)
	var start=(d.history.size()*7+match_info.id)%20
	for i in 3: topics.append((start+i*7)%20)
	d.press=topics.slice(0,3)

static func lines(c):
	var d=c.d
	var foe=d.roster[d.contract.id]
	var fields={"foe":foe.name,"height":foe.cm,"gym":c.Content.GYMS[d.coach][0],"coach":c.Content.GYMS[d.coach][1],
		"league":c.promotion().mark,"class":c.division_name().to_lower(),"purse":"$%d"%d.contract.purse,"style":c.Content.STYLES[foe.style].to_lower()}
	var result=[]
	for text in QUESTIONS[d.press[0]]: result.append(text.format(fields))
	return result
