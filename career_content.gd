extends RefCounted

const DIVISIONS=["Flyweight","Bantamweight","Featherweight","Lightweight","Welterweight","Middleweight","Light Heavyweight","Heavyweight"]
const LIMITS=[125,135,145,155,170,185,205,265]
const HEIGHTS=[165,170,174,177,180,183,187,190]
const COUNTRIES=["Estonia","Brazil","Canada","England","France","Georgia","Ireland","Japan","Mexico","Nigeria","Poland","Spain","Sweden","USA","Australia","New Zealand","South Africa","Finland","Germany","Kazakhstan","China","Netherlands"]
const BEARDS=["Clean shaven","Stubble","Beard"]
const HAIR_COLORS=["Natural","Black","Chestnut","Copper","Blond","Silver"]
const DYES=["","191618","523023","9a4826","c9a264","928e86"]
const STYLES=["Boxer","Kickboxer","Wrestler","Counter striker","Pressure fighter","Submission artist"]
const SKIN=["643923","8b5034","a76d4b","c18b63","d89d78","e0b294"]
const HAIR=["Shaved","Dark fade","Copper crop","Blond fade","Coils","Buzz cut",
	"Middle part","Slick back","Long curtains","Quiff","High top","Topknot","Mohawk","Side part",
	"French crop","Cornrows","Afro","Faux hawk","Fringe","Surfer","Curly fringe","Mullet"]
const SPONSORS=["Jetwave","Polar Run","Orbit Fit","Voltshift"]
const FIRST=["Leo","Nico","Ivo","Caleb","Yuri","Dario","Rafi","Dante","Kenji","Omar","Arun",
	"Marek","Noah","Luka","Elias","Ciro","Jalen","Ivan","Enzo","Soren","Yuto","Malik",
	"Tomas","Amir","Kai","Bruno","Hugo","Leon","Andre","Emil","Rayan","Finn","Thiago"]
const LAST=["Varga","Costa","Lane","Reed","Bello","Ortiz","Price","Sato","Berg","Dean","Khan",
	"Volkov","Frost","Grant","Silva","Ward","Cruz","Ivers","Zane","Lyons","Nash","Hayes",
	"Rook","Pike","Drake","Cole","Diallo","Martins","Kovacs","King","Okafor","Park","Meier"]

# Gym, coach, favored drill, per-camp fee, coaching cue.
const GYMS=[
	["Dockside MMA","Ana Silva",0,0,"Start with the jab. Bring the rear hand straight back."],
	["Southpaw Club","Idris Kane",0,65,"Stay loose. Hit the center of the target as it passes."],
	["Ironbridge","Nina Park",1,70,"Read the first movement. Commit once you see the cue."],
	["Summit Athletics","Rui Cruz",2,55,"Find an even rhythm. Two clean rounds beat one sprint."],
	["Atlas Combat","Owen Reid",1,135,"Keep your hips heavy. Strip the grip before turning in."],
	["Redline Lab","Maya Frost",3,120,"Change levels as the jab retracts."]]
const COACH_XP=[1,2,1,1,2,2]
const AFFINITY=[0,2,3,1,2,1]
const DRILLS=["Combo calls","Pass defense","Footwork","Shot entries"]
const STATS=["Striking","Grappling","Cardio","Takedowns"]

static func initial_wins(index):
	return 3+index/2+(10-index%11)

static func starting_rating(index):
	return 59+index/11+(10-index%11)/5

static func roster_entry(division,index):
	var n=(index*13+division*7)%33
	var family=(index*7+division*5)%33
	if index==0 and division==1: family=0
	var base=HEIGHTS[division]
	return {"name":FIRST[(index+division*11)%33]+" "+LAST[family],
		"age":22+(index*7+division*3)%16,"country":(index*3+division)%COUNTRIES.size(),
		"beard":(index/2+division)%3,"dye":0,"style":(index*5+division*3)%6,"skin":(n+index/3+division*2)%6,
		"sponsor":index%4,"hair":(index*7+division*3)%HAIR.size(),"cm":base+(index*7+division*5)%13-6,
		"kit":(index*7+division)%20,"w":initial_wins(index),"l":n%6,
		"form":[], "heat":0,"series":[0,0,0]}

# Choices specify cash, fans, fatigue and rivalry heat. They never roll combat outcomes.
const EVENTS=[
	["The callout","Your last opponent says you got lucky. The cameras are still rolling.",["Fire back",0,90,3,3],["Give credit",0,30,-5,-1]],
	["Hometown seminar","A local academy wants you to teach a Sunday class.",["Teach",100,45,8,0],["Rest",0,0,-12,0]],
	["The rematch","Your opponent wants an immediate rematch on the next card.",["Make it personal",0,75,0,4],["Stay quiet",0,15,-5,-1]],
	["New sponsor","A boot maker offers cash for a day in the studio.",["Shoot the ad",145,25,9,0],["Protect recovery",0,0,-10,0]],
	["Missing corner","Your regular cutman is away. An experienced replacement is available.",["Hire the pro",-60,0,-15,0],["Ask a teammate",0,15,0,0]],
	["Open workout","The crowd asks for one more round on the pads.",["Put on a show",25,80,7,0],["Keep it short",0,20,-7,0]],
	["The podcast","A host wants the story behind the fight.",["Tell all",65,75,4,2],["Talk technique",20,30,0,-1]],
	["Long way home","The cheap flight has two overnight connections.",["Direct flight",-95,0,-18,0],["Take the bus",0,0,4,0]],
	["Gym fundraiser","The youth team needs help getting to its first tournament.",["Sponsor the trip",-80,140,0,0],["Share their story",0,35,0,0]],
	["Cold plunge","A recovery clinic has an opening today.",["Book it",-45,0,-14,0],["Walk it off",0,0,-5,0]],
	["Leaked footage","A sparring clip is trending beside a jab from your opponent.",["Post the full round",0,85,2,2],["Keep camp private",0,5,-6,-1]],
	["Equipment deal","A glove brand wants exclusive rights to your training footage.",["Sign it",125,5,4,0],["Film your own",0,85,3,0]],
	["Bad blood","Your opponent reaches for a handshake at the press table.",["Shake hands",0,40,-4,-2],["Walk past",0,60,0,3]],
	["Sparring invite","A visiting champion wants a hard session.",["Go live",35,120,12,0],["Study tape",0,10,-8,0]],
	["Late checkout","Your team has a long wait before the airport opens.",["Get rooms",-55,0,-13,0],["Meet the fans",0,55,3,0]],
	["Homecoming","The town council offers you the mic at a local derby.",["Take the stage",60,95,6,0],["Send a message",0,25,-4,0]],
	["Second corner","A teammate needs you at a regional show across town.",["Corner them",70,35,6,0],["Help at practice",0,20,-4,0]],
	["Poster dispute","Your opponent got the headline spot on a joint poster.",["Demand a change",0,75,4,3],["Let it go",0,5,-8,-1]],
	["Fight photos","A ringside photographer offers you a set of prints for your fans.",["Order prints",-50,115,0,0],["Post a recap",0,25,0,0]],
	["Extra shift","Your old employer needs help for a weekend.",["Pick up the shift",170,0,12,0],["Keep the weekend",0,0,-10,0]]
]
