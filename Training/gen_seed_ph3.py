#!/usr/bin/env python3
"""Round 3 of Philippine seed data: writes seed_additions_ph3.csv.

Brands and products a Filipino household buys, by category, from:
  * Wikipedia: List of restaurant chains / supermarket chains in the
    Philippines, List of Philippine dishes;
  * sari-sari and grocery best-seller guides (NielsenIQ 2014, Peddlr,
    PinoyNegosyo price lists);
  * the product lines of the big local makers (URC/Jack n Jill, Monde Nissin,
    NutriAsia, Century Pacific, San Miguel, Unilab, P&G, Unilever).

Products are written as brand + product + variant, the way receipts name
them; `expand_variants.py` then renders POS-style short forms of each.
Run from the repo root:
    python3 Training/gen_seed_ph3.py && python3 Training/merge_seed.py
"""
import csv
import itertools
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "seed_additions_ph3.csv")

rows: list[tuple[str, str]] = []


def add(category: str, *items: str) -> None:
    for item in items:
        rows.append((" ".join(item.split()), category))


def combos(category: str, brands, products) -> None:
    for brand, product in itertools.product(brands, products):
        add(category, f"{brand} {product}")


# ------------------------------------------------------------------ groceries
combos("groceries", ["Lucky Me"], [
    "Pancit Canton Original", "Pancit Canton Chilimansi", "Pancit Canton Kalamansi",
    "Pancit Canton Sweet and Spicy", "Pancit Canton Extra Hot Chili", "Beef Mami", "Chicken Mami",
    "La Paz Batchoy", "Bulalo", "Supreme Bulalo", "Spicy Bulalo", "Sotanghon Guisado",
    "Jjamppong", "Instant Mami Beef", "Supreme Seafood", "Go Cup Beef", "Go Cup Seafood",
    "Special Molo", "Pancit Bihon"])
combos("groceries", ["Payless"], ["Pancit Shanghai", "Xtra Big Pancit Canton", "Instant Mami Beef"])
combos("groceries", ["Nissin"], [
    "Cup Noodles Seafood", "Cup Noodles Beef", "Cup Noodles Spicy Seafood", "Yakisoba",
    "Ramen Chicken", "Ramen Seafood", "Ramen Beef", "Eggnog Cookies", "Butter Coconut", "Wafer Choco",
    "Cracklings", "Pillows"])
add("groceries", "Quickchow Pancit Canton", "Mama Instant Noodles", "Samyang Buldak Ramen",
    "Shin Ramyun", "Indomie Mi Goreng", "Maggi Noodles")
combos("groceries", ["Century Tuna"], [
    "Flakes in Oil", "Flakes Hot and Spicy", "Flakes Calamansi", "Flakes in Vegetable Oil",
    "Chunks in Brine", "Caldereta", "Hot and Spicy Big", "Lite", "Sisig"])
combos("groceries", ["555", "Ligo", "Mega", "Youngs Town", "Atami", "Hakata"], [
    "Sardines in Tomato Sauce", "Sardines Hot", "Sardines Green"])
combos("groceries", ["555 Tuna", "Blue Bay Tuna"], ["Afritada", "Adobo", "Caldereta", "Mechado", "Flakes"])
combos("groceries", ["Argentina", "Purefoods", "CDO", "Delimondo", "Swift", "Winner", "Bingo"], [
    "Corned Beef", "Meat Loaf", "Beef Loaf", "Vienna Sausage"])
add("groceries", "CDO Karne Norte", "CDO Liver Spread", "Reno Liver Spread", "Spam Classic",
    "Spam Lite", "Ma Ling Pork Luncheon Meat", "Libbys Vienna Sausage", "San Marino Corned Tuna",
    "Fiesta Fruit Cocktail", "Del Monte Fruit Cocktail", "Del Monte Pineapple Tidbits",
    "Jolly Mushroom Pieces", "Jolly Whole Kernel Corn", "Jolly Kaong", "Jolly Nata de Coco",
    "Pork and Beans", "Baked Beans", "Green Peas Canned", "Coconut Milk Canned", "Gata Kara",
    "Alaska Evaporada", "Alaska Condensada", "Carnation Evap", "Jersey Condensed Milk",
    "Nestle All Purpose Cream", "Alaska Crema", "Angel Evaporada")
combos("groceries", ["Datu Puti", "Silver Swan", "Marca Pina", "Lorins", "Rufina", "Kikkoman"], [
    "Soy Sauce", "Vinegar", "Patis"])
add("groceries", "Datu Puti Oyster Sauce", "Mama Sitas Oyster Sauce", "Lee Kum Kee Oyster Sauce",
    "Datu Puti Spiced Vinegar", "Sukang Iloko", "Coconut Vinegar", "Cane Vinegar")
combos("groceries", ["Mama Sitas"], [
    "Sinigang Mix", "Kare Kare Mix", "Caldereta Mix", "Adobo Mix", "Palabok Mix", "Barbecue Marinade",
    "Tocino Mix", "Menudo Mix"])
combos("groceries", ["Knorr"], [
    "Sinigang sa Sampalok Mix", "Sinigang na may Gabi", "Chicken Cubes", "Pork Cubes", "Beef Cubes",
    "Liquid Seasoning", "Ginataang Gulay Mix", "Real Mayo", "Complete Recipe Mix"])
add("groceries", "Maggi Magic Sarap", "Maggi Savor Classic", "Ajinomoto Umami Seasoning",
    "Aji-Ginisa", "Vetsin", "Iodized Salt", "Rock Salt", "Black Pepper Ground", "Paprika",
    "Laurel Leaves", "McCormick Garlic Powder", "Mang Tomas All Purpose Sauce",
    "Barrio Fiesta Bagoong", "Kamayan Bagoong", "Lechon Sauce", "Peanut Butter Lily's",
    "Ladys Choice Peanut Butter", "Skippy Peanut Butter", "Clara Ole Pasta Sauce", "Hunts Tomato Sauce",
    "Del Monte Tomato Sauce", "Del Monte Filipino Style Spaghetti Sauce", "Del Monte Italian Style Spaghetti Sauce",
    "UFC Banana Catsup", "Jufran Banana Sauce", "Del Monte Banana Catsup", "Heinz Tomato Ketchup",
    "Best Foods Mayonnaise", "Kewpie Mayonnaise", "Clara Ole Cheese Dip", "Kimball Tomato Sauce")
combos("groceries", ["Baguio", "Minola", "Golden Fiesta", "Jolly", "Spring", "Simply"], [
    "Cooking Oil", "Palm Oil", "Canola Oil"])
add("groceries", "Star Margarine", "Buttercup", "Dari Creme", "Anchor Butter", "Magnolia Butter",
    "Eden Cheese", "Magnolia Cheezee", "Kraft Cheddar Cheese", "Quickmelt Cheese",
    "Magnolia Quickmelt", "Kesong Puti", "Cream Cheese", "Nestle Cream")
combos("groceries", ["Oishi"], [
    "Prawn Crackers", "Pillows Chocolate", "Ridges Cheese", "Martys Cracklin", "Potato Fries",
    "Bread Pan Toasted Garlic", "Kirei Yummy Flakes", "Smart C Orange", "Fishda", "Rinbee Cheese",
    "Crispy Patata", "Wafu", "Gourmet Picks"])
combos("groceries", ["Jack n Jill"], [
    "Nova Country Cheddar", "Piattos Cheese", "Piattos Roadhouse Barbecue", "Chippy Barbecue",
    "Roller Coaster Cheddar", "Mr Chips", "Tortillos", "Cloud 9 Classic", "Magic Creams",
    "Presto Creams", "Big Bang", "Maxx Menthol Candy", "Cream-O Vanilla", "Chiz Curls",
    "Potato Chips Sour Cream", "Calbee Potato Chips"])
combos("groceries", ["Leslies"], ["Clover Chips", "Cheezy", "Chiz Curls", "Clover Bits"])
combos("groceries", ["Rebisco"], ["Crackers", "Choco Crackers", "Butter Cream", "Sandwich Peanut Butter"])
combos("groceries", ["Monde"], ["Mamon", "Special Mamon", "Butter Cookies", "Mamon Twin", "Nissin Cookies"])
combos("groceries", ["M.Y. San"], ["Grahams Crackers", "Fita Crackers", "Bingo Sandwich", "Cheese Sticks"])
add("groceries", "Magic Flakes", "Lemon Square Cheese Cake", "Lemon Square Custard Cake",
    "Ricoa Curly Tops", "Ricoa Flat Tops", "Goya Chocolate", "Choc Nut", "Hany Milk Chocolate",
    "Fudgee Barr", "Hansel Crackers", "Voice Crackers", "Combi Choco", "Hello Pan", "Super Crunch",
    "Rebisco Hansel", "Nips Chocolate", "Tootsie Roll", "White Rabbit Candy", "Kopiko Candy",
    "Mentos Mint", "Halls Menthol", "Storck Candy", "Snickers", "KitKat", "Toblerone",
    "Cadbury Dairy Milk", "Hersheys Kisses", "Nestle Crunch", "Pringles Original", "Lays Classic",
    "Doritos Nacho", "Cheetos", "Boy Bawang Cornick", "Ding Dong Mixed Nuts", "Growers Peanuts",
    "Nagaraya Cracker Nuts", "Marty's Vegetarian Chicharon", "Chicharon Bulaklak Snack", "Otap",
    "Polvoron", "Pastillas de Leche", "Yema Candy", "Piaya", "Barquillos", "Rosquillos", "Hopia Mongo",
    "Hopia Ube")
add("groceries", "Gardenia Classic White Bread", "Gardenia Wheat Raisin", "Gardenia Pandesal",
    "Gardenia High Fiber Wheat", "Walter Bread", "Uncle Toms Bread", "Pinoy Tasty", "Pinoy Pandesal",
    "Tasty Bread", "Monay", "Ensaymada", "Spanish Bread", "Pan de Coco", "Kababayan", "Cheese Bread")
combos("groceries", ["Coke", "Coca-Cola", "Pepsi", "Royal", "Sprite", "Mountain Dew", "7Up", "Mirinda",
                     "RC Cola", "Sarsi"], ["Mismo", "1.5L", "Can", "Litro", "Zero"])
add("groceries", "Zesto Orange", "Tang Orange", "Tang Pineapple", "Eight O'Clock Juice",
    "C2 Green Tea Apple", "C2 Solo", "Nestea Lemon", "Minute Maid Pulpy Orange", "Del Monte Pineapple Juice",
    "Del Monte Four Seasons", "Wilkins Distilled Water", "Absolute Distilled Water", "Summit Water",
    "Natures Spring Water", "Viva Mineral Water", "Gatorade Blue Bolt", "Pocari Sweat", "Cobra Energy Drink",
    "Sting Energy Drink", "Red Bull", "Extra Joss", "Lipovitan", "Vitamilk Soya", "Zesto Big 250",
    "Milo 3in1", "Milo Powdered", "Ovaltine", "Energen Chocolate", "Bear Brand Powdered Milk",
    "Bear Brand Fortified", "Bear Brand Swak", "Alaska Powdered Milk", "Birch Tree Fortified",
    "Nido Fortigrow", "Anchor Full Cream Milk", "Magnolia Fresh Milk", "Nestle Fresh Milk",
    "Selecta Fortified Milk", "Alaska Fresh Milk", "Dutch Mill Yoghurt Drink", "Yakult",
    "Nestle Yogurt", "Selecta Cornetto", "Selecta Ice Cream Double Dutch", "Magnolia Ice Cream Ube Keso",
    "Nestle Ice Cream Rocky Road", "Arce Dairy Ice Cream", "Fruitas Buko Juice")
combos("groceries", ["Nescafe", "Great Taste", "Kopiko", "San Mig Coffee", "Nescafe Classic"], [
    "3in1 Original", "Brown", "Black", "White Coffee", "Twin Pack"])
add("groceries", "Kopiko Blanca", "Kopiko Brown", "Great Taste White", "Nescafe Gold", "Nescafe Creamy White",
    "Coffee Mate", "Bear Brand Coffee", "Lipton Yellow Label Tea", "Ginger Tea Salabat",
    "Lipton Iced Tea Powder", "Nestea Iced Tea Powder")
combos("groceries", ["San Miguel", "Red Horse", "San Mig Light", "San Mig Strong Ice", "Colt 45",
                     "Tanduay", "Emperador", "Ginebra San Miguel", "GSM Blue", "Alfonso", "Fundador",
                     "Smirnoff Mule", "Bacardi", "Novellino"], ["Bottle", "Can", "Litro", "Pint"])
add("groceries", "Sinandomeng Rice", "Dinorado Rice", "Jasmine Rice", "Milagrosa Rice", "Angelica Rice",
    "Coco Pandan Rice", "Well Milled Rice", "Regular Milled Rice", "NFA Rice", "Malagkit Rice",
    "Glutinous Rice", "Brown Rice", "Red Rice", "Black Rice", "Japanese Rice", "Rice 25kg Sack")
add("groceries", "White Sugar", "Brown Sugar", "Washed Sugar", "Refined Sugar", "Muscovado Sugar",
    "All Purpose Flour", "Maya All Purpose Flour", "Wellington Flour", "Pinoy Hotcake Mix",
    "Maya Pancake Mix", "Calumet Baking Powder", "Cornstarch", "Holiday Bread Crumbs", "Panko",
    "Tempura Batter Mix", "Crispy Fry Breading Mix", "Ready Mix Leche Flan", "Gulaman Bar",
    "Mr Gulaman", "Sago Pearls", "Tapioca Pearls", "Condensed Milk", "Evaporated Milk")
combos("groceries", ["Purefoods Tender Juicy", "CDO Idol", "Virginia", "Mekeni", "Holiday", "Swift"], [
    "Hotdog Classic", "Hotdog Jumbo", "Cheesedog"])
combos("groceries", ["Pampangas Best", "CDO Funtastyk", "Mekeni", "Purefoods"], [
    "Pork Tocino", "Chicken Tocino", "Skinless Longganisa", "Longganisa Hamonado", "Pork Tapa", "Beef Tapa"])
add("groceries", "Purefoods Fiesta Ham", "Majestic Ham", "Purefoods Bacon", "Purefoods Chicken Nuggets",
    "Magnolia Chicken Nuggets", "CDO Ulam Burger", "Purefoods Beef Burger", "Frozen French Fries",
    "Frozen Siomai", "Frozen Lumpia Shanghai", "Frozen Kikiam", "Frozen Fish Balls", "Frozen Squid Balls",
    "Frozen Chicken Balls", "Frozen Embutido", "Frozen Siopao", "Frozen Dumplings")
add("groceries", "Cerelac Rice", "Gerber Puree", "Marlboro Red", "Marlboro Lights", "Fortune Red",
    "Winston Red", "Mighty Red", "Hope Cigarettes", "Philip Morris", "Ice Tubig", "Ice Candy",
    "Yelo Tube Ice", "Load Ice")

# --------------------------------------------------------------- produce (fresh)
add("produce", *[f"{v}" for v in [
    "Kangkong", "Pechay", "Pechay Baguio", "Talong", "Ampalaya", "Sitaw", "Okra", "Kalabasa", "Sayote",
    "Repolyo", "Carrots", "Patatas", "Sibuyas Pula", "Sibuyas Puti", "Bawang", "Kamatis", "Luya",
    "Malunggay", "Gabi", "Labanos", "Togue", "Upo", "Patola", "Mustasa", "Saluyot", "Alugbati",
    "Siling Labuyo", "Siling Haba", "Kamote", "Kamoteng Kahoy", "Mais", "Sweet Corn", "Baguio Beans",
    "Broccoli", "Cauliflower", "Lettuce Romaine", "Cucumber", "Pipino", "Bell Pepper", "Celery",
    "Wansoy", "Dahon ng Sibuyas", "Tanglad", "Puso ng Saging", "Langka Hilaw", "Ubod", "Bataw",
    "Kundol", "Singkamas", "Ube", "Taro", "Mushroom Fresh", "Sitsaro", "Asparagus"]])
add("produce", *[
    "Saging Saba", "Saging Lakatan", "Saging Latundan", "Senorita Banana", "Mangga Carabao",
    "Mangga Hilaw", "Indian Mango", "Papaya Hinog", "Pinya", "Pakwan", "Melon", "Lanzones", "Rambutan",
    "Mangosteen", "Durian", "Calamansi", "Dalandan", "Suha", "Pomelo", "Atis", "Guyabano", "Chico",
    "Santol", "Avocado", "Bayabas", "Duhat", "Macopa", "Kaimito", "Marang", "Apple Fuji", "Apple Washington",
    "Orange Navel", "Ponkan", "Grapes Red Globe", "Pears", "Strawberry Baguio", "Buko", "Niyog Gadgad",
    "Kiwi", "Dragon Fruit"])
combos("produce", ["Pork"], ["Kasim", "Pigue", "Laman", "Pata", "Ribs", "Giniling", "Tenderloin", "Chop",
                             "Belly", "Ulo", "Lechon Cut", "Buto-buto", "Adobo Cut", "Sinigang Cut"])
combos("produce", ["Chicken"], ["Leg Quarter", "Breast Fillet", "Wings", "Atay", "Balunbalunan", "Paa",
                                "Whole Dressed", "Drumstick", "Thigh Fillet", "Neck", "Tinola Cut"])
combos("produce", ["Beef"], ["Kalitiran", "Brisket", "Shank Bulalo", "Tenderloin", "Sirloin", "Giniling",
                             "Tapa Cut", "Kenchi", "Tripe Tuwalya", "Short Ribs"])
add("produce", "Bangus Whole", "Bangus Boneless", "Bangus Belly", "Tilapia Whole", "Galunggong",
    "Tamban", "Tulingan", "Tanigue Steak", "Lapu-lapu", "Maya-maya", "Dalagang Bukid", "Hasa-hasa",
    "Matambaka", "Salmon Head", "Salmon Belly", "Hipon Suahe", "Sugpo", "Pusit Fresh", "Tahong",
    "Halaan", "Alimasag", "Alimango", "Talaba", "Daing na Bangus", "Tuyo", "Tinapa", "Dried Pusit",
    "Dilis", "Itlog Medium", "Itlog Large", "Itlog Jumbo", "Eggs Tray", "Salted Egg", "Itlog na Pula",
    "Quail Eggs", "Pugo Eggs", "Tokwa", "Fresh Tofu", "Taho")

# ---------------------------------------------------------------------- dining
dishes = [
    "Adobo", "Afritada", "Bopis", "Camaron Rebosado", "Chicken Pastel", "Crispy Pata", "Crispy Tadyang",
    "Daing", "Embutido", "Escabeche", "Giniling", "Halabos na Hipon", "Hamonado", "Humba",
    "Inasal na Manok", "Inihaw na Liempo", "Kaldereta", "Kinilaw", "Lechon", "Lechon Kawali",
    "Lengua Estofada", "Lumpiang Shanghai", "Lumpiang Sariwa", "Mechado", "Morcon", "Paksiw na Lechon",
    "Pata Tim", "Pinakbet", "Laing", "Relleno", "Sarsiado", "Sisig", "Tapa", "Tortang Talong", "Ukoy",
    "Batchoy", "Bicol Express", "Bulalo", "Callos", "Dinengdeng", "Dinuguan", "Ginataang Gulay",
    "Kare-Kare", "Mami", "Menudo", "Nilagang Baka", "Pancit Molo", "Papaitan", "Beef Pares", "Pochero",
    "Sinigang na Baboy", "Sinigang na Hipon", "Sinigang na Bangus", "Sopas", "Tinolang Manok",
    "Pancit Lomi", "Misua", "Pancit Canton Guisado", "Pancit Bihon Guisado", "Pancit Malabon",
    "Pancit Palabok", "Filipino Spaghetti", "Sotanghon Soup", "Ginisang Monggo", "Arroz Caldo", "Lugaw",
    "Goto", "Champorado", "Paella", "Sinangag", "Tapsilog", "Tosilog", "Longsilog", "Bangsilog",
    "Cornsilog", "Hotsilog", "Chicksilog", "Spamsilog", "Lechon Manok", "Liempo Inihaw", "Chicken Inasal",
    "Pork Barbecue", "Isaw", "Betamax", "Kwek Kwek", "Tokneneng", "Fishball", "Kikiam", "Squidball",
    "Siomai", "Siopao Asado", "Siopao Bola-bola", "Tokwat Baboy", "Chicharon Bulaklak", "Gising Gising",
    "Crispy Kangkong", "Sizzling Sisig", "Sizzling Bulalo", "Sizzling Tofu", "Sizzling Gambas",
    "Gambas al Ajillo", "Calamares", "Buttered Chicken", "Garlic Butter Shrimp", "Chopsuey",
    "Fried Chicken", "Fried Tilapia", "Fried Bangus", "Grilled Pusit", "Grilled Tuna Panga",
    "Grilled Liempo", "Lechon Belly", "Pork Steak Bistek", "Bistek Tagalog", "Beef Caldereta",
    "Kalderetang Kambing", "Papaitan Kambing", "Kilawing Kambing", "Laswa", "Kansi", "Binagoongan",
    "Ginataang Hipon", "Ginataang Kalabasa", "Pinangat", "Halo-Halo", "Leche Flan", "Buko Pandan",
    "Mais con Yelo", "Saba con Yelo", "Turon", "Banana Cue", "Camote Cue", "Maruya", "Bibingka",
    "Puto Bumbong", "Kutsinta", "Sapin-sapin", "Biko", "Suman", "Palitaw", "Maja Blanca", "Ube Halaya",
    "Buko Pie", "Mango Float", "Crema de Fruta", "Sorbetes", "Taho Cup", "Buko Shake", "Mango Shake",
    "Avocado Shake", "Fruit Shake", "Iced Tea Pitcher", "Bottomless Iced Tea", "Calamansi Juice",
    "Sago't Gulaman", "Extra Rice", "Plain Rice", "Garlic Rice", "Java Rice", "Bagoong Rice",
    "Platter of Rice", "Rice Bucket", "Softdrinks in Can", "Bottled Water Restaurant", "Service Water",
]
add("dining", *dishes)
add("dining", *[f"Jollibee {x}" for x in [
    "Chickenjoy 2pc", "Yumburger", "Cheesy Yumburger", "Jolly Spaghetti", "Burger Steak",
    "Palabok Fiesta", "Peach Mango Pie", "Jolly Hotdog", "Champ", "Tuna Pie", "Coke Float", "Chickenjoy Bucket",
    "Jolly Crispy Fries", "Sundae"]])
add("dining", *[f"McDonald's {x}" for x in [
    "Big Mac", "McChicken", "Quarter Pounder", "Cheeseburger", "McFloat", "McFlurry Oreo", "Hot Fudge Sundae",
    "Hash Browns", "Hotcakes", "Longganisa Breakfast", "Chicken McDo", "McSpaghetti", "French Fries",
    "Apple Pie", "Burger McDo", "McCrispy", "Chicken Fillet"]])
add("dining", *[f"Chowking {x}" for x in [
    "Chao Fan", "Lauriat", "Halo-Halo", "Siopao", "Siomai", "Wonton Mami", "Beef Mami", "Lumpiang Shanghai",
    "Chinese Style Fried Chicken", "Pancit Canton", "Sweet and Sour Pork", "Beef Wonton Noodles"]])
add("dining", *[f"Mang Inasal {x}" for x in ["Paa Large", "Pecho", "PM1", "PM2", "Halo-Halo", "Palabok",
                                             "Pork Barbecue", "Sisig", "Extra Rice"]])
add("dining", *[f"Greenwich {x}" for x in ["Overload Pizza", "Lasagna Supreme", "Hawaiian Overload",
                                           "Ultimate Overload", "Baked Macaroni"]])
add("dining", *[f"{b} {x}" for b, x in [
    ("Max's", "Fried Chicken"), ("Max's", "Kare-Kare"), ("Max's", "Caramel Cake"), ("Shakey's", "Managers Choice"),
    ("Shakey's", "Chicken n Mojos"), ("Shakey's", "Thin Crust Pizza"), ("KFC", "Original Recipe"),
    ("KFC", "Zinger"), ("KFC", "Famous Bowl"), ("KFC", "Fun Shots"), ("KFC", "Gravy"),
    ("Pizza Hut", "Super Supreme"), ("Pizza Hut", "Pan Pizza Pepperoni"), ("Pizza Hut", "Hawaiian Supreme"),
    ("Andok's", "Litson Manok"), ("Andok's", "Liempo"), ("Bonchon", "Chicken Wings Soy Garlic"),
    ("Bonchon", "Bulgogi Bowl"), ("Starbucks", "Caffe Latte"), ("Starbucks", "Java Chip Frappuccino"),
    ("Starbucks", "Caramel Macchiato"), ("Starbucks", "Americano"), ("Potato Corner", "Cheese Fries Mega"),
    ("Army Navy", "Burrito"), ("Kenny Rogers", "Quarter Chicken"), ("Red Ribbon", "Black Forest Cake"),
    ("Goldilocks", "Ube Cake"), ("Goldilocks", "Polvoron"), ("Tokyo Tokyo", "Bento"), ("Yellow Cab", "NY Classic"),
    ("Chooks to Go", "Roasted Chicken"), ("Dunkin", "Donut Box"), ("Krispy Kreme", "Original Glazed Dozen"),
    ("Zagu", "Pearl Shake"), ("Serenitea", "Wintermelon Milk Tea"), ("Gong Cha", "Brown Sugar Milk Tea"),
    ("Macao Imperial", "Cream Cheese Milk Tea"), ("Shawarma Shack", "Shawarma Rice"), ("Turks", "Shawarma Wrap"),
    ("Angels Burger", "Buy 1 Take 1"), ("Burger Machine", "Burger"), ("Mister Donut", "Pon de Ring"),
    ("Pancake House", "Taco Pie"), ("Dencios", "Sisig"), ("Gerry's Grill", "Inihaw na Pusit"),
    ("Kuya J", "Crispy Pata"), ("Cabalen", "Buffet"), ("Vikings", "Lunch Buffet"),
    ("Samgyupsalamat", "Unlimited Pork"), ("Ramen Nagi", "Butao King"), ("Mixue", "Ice Cream Cone"),
    ("Tim Hortons", "Iced Capp"), ("Pickup Coffee", "Spanish Latte")]])
add("dining", "Milk Tea Wintermelon", "Milk Tea Okinawa", "Milk Tea Taro", "Brown Sugar Pearl Milk",
    "Iced Coffee", "Spanish Latte", "Cafe Latte", "Cappuccino", "Hot Chocolate", "Frappe", "Burger and Fries Meal",
    "Chicken Meal", "Spaghetti Meal", "Kiddie Meal", "Value Meal", "Family Bucket", "Party Tray Pancit",
    "Pizza Large", "Pizza Family Size", "Samgyupsal Unli", "Shabu Shabu", "Ramen Tonkotsu", "Gyoza",
    "Karaage", "Tempura", "Sushi Platter", "Bento Box", "Korean Fried Chicken", "Tteokbokki", "Bibimbap",
    "Dimsum", "Hakaw", "Xiao Long Bao", "Chicken Wings Buffalo", "Nachos Overload", "Fish and Chips",
    "Clubhouse Sandwich", "Carbonara", "Lasagna", "Baked Macaroni", "Corkage Fee", "Takeout Container Fee",
    "GrabFood Delivery", "Foodpanda Delivery")

# ----------------------------------------------------------------- essentials
combos("essentials", ["Safeguard"], ["Pure White Bar", "Lemon Fresh Bar", "Floral Pink", "Body Wash",
                                     "Family Pack", "Active Fresh"])
combos("essentials", ["Palmolive", "Sunsilk", "Cream Silk", "Head & Shoulders", "Pantene", "Dove", "Clear",
                      "Rejoice", "Tresemme", "Herbal Essences"], ["Shampoo", "Conditioner", "Sachet"])
combos("essentials", ["Colgate", "Close Up", "Hapee", "Sensodyne", "Happee", "Unique", "Beam"], [
    "Toothpaste", "Fresh Toothpaste", "Toothpaste Twin Pack"])
add("essentials", "Oral-B Toothbrush", "Colgate Toothbrush", "Listerine Mouthwash", "Colgate Plax",
    "Dental Floss", "Dove Beauty Bar", "Silka Papaya Soap", "Likas Papaya Soap", "Kojie San Soap",
    "Belo Whitening Soap", "Block and White Soap", "Johnsons Baby Soap", "Johnsons Baby Powder",
    "Johnsons Baby Oil", "Johnsons Cotton Buds", "Bioderm Soap", "Irish Spring Soap", "Lux Soap",
    "Rexona Deodorant", "Nivea Deodorant", "Dove Deodorant", "Axe Body Spray", "Vaseline Lotion",
    "Nivea Lotion", "Jergens Lotion", "Ponds Facial Wash", "Ponds Cold Cream", "Olay Moisturizer",
    "Cetaphil Cleanser", "Garnier Micellar", "Belo Sunscreen", "Biore Sunscreen", "Human Nature Shampoo",
    "Bench Atlantis Cologne", "Bench Daily Scent", "Penshoppe Cologne", "Gillette Razor", "Bic Razor",
    "Modess Napkin", "Whisper Napkin", "Sisters Napkin", "Charmee Napkin", "Modess Pantyliner",
    "Whisper Pantyliner", "Kotex Napkin", "Feminine Wash Lactacyd", "Gynepro Feminine Wash",
    "Green Cross Alcohol", "Casino Alcohol", "Biogenic Alcohol", "Hand Sanitizer", "Wet Wipes",
    "Femme Facial Tissue", "Kleenex Tissue", "Cotton Balls", "Hair Gel Gatsby", "Hair Wax", "Hair Color",
    "Bench Fix Hair Gel", "Nail Polish", "Nail Cutter", "Comb", "Shaving Cream", "Lip Balm",
    "Maybelline Lipstick", "Face Powder", "BB Cream", "Eyeliner")
combos("essentials", ["Pampers", "EQ Dry", "EQ Pants", "Huggies", "MamyPoko", "Lampein", "Drypers",
                      "Unilove", "Moony"], ["Diapers Small", "Diapers Medium", "Diapers Large", "Diapers XL",
                                            "Baby Pants XXL"])
add("essentials", "Baby Wipes Unscented", "Pigeon Feeding Bottle", "Baby Bottle Nipple", "S-26 Gold",
    "Promil Four", "Nan Optipro", "Enfamil A+", "Enfagrow", "Bonamil", "Lactum 3+", "Similac",
    "Cerelac Wheat", "Johnsons Baby Shampoo", "Tiny Buds Baby Powder", "Baby Rash Cream")

# ------------------------------------------------------------------ household
combos("household", ["Tide", "Ariel", "Surf", "Champion", "Breeze", "Pride", "Wings", "Bonux", "Calla"], [
    "Powder Detergent", "Liquid Detergent", "Bar", "Sachet"])
combos("household", ["Downy", "Del", "Surf", "Calla", "Comfort"], [
    "Fabric Conditioner", "Fabcon Sachet", "Antibac Fabcon"])
add("household", "Zonrox Bleach Original", "Zonrox Colorsafe", "Domex Toilet Cleaner", "Harpic Toilet Cleaner",
    "Mr Muscle Kitchen", "Joy Dishwashing Liquid Lemon", "Joy Dishwashing Kalamansi", "Smart Dishwashing",
    "Axion Paste", "Axion Dishwashing Liquid", "Lysol Disinfectant Spray", "Baygon Multi Insect Killer",
    "Baygon Mosquito Coil", "Katol", "Raid Mat", "Off Lotion", "Glade Air Freshener", "Ambi Pur", "Pledge",
    "Scotch-Brite Sponge", "Steel Wool", "Trash Bag Large", "Garbage Bag", "Sando Bag", "Plastic Labo",
    "Ice Bag", "Glad Wrap", "Cling Wrap", "Aluminum Foil", "Ziplock Bag", "Paper Towel", "Table Napkin",
    "Bathroom Tissue", "Toilet Paper 12 Rolls", "Femme Bathroom Tissue", "Sanicare Tissue", "Posporo",
    "Matches", "Candles", "Lighter", "Charcoal Uling", "LPG Refill", "Gasul Refill", "Solane Refill",
    "Eveready Batteries AA", "Energizer AA", "Walis Tambo", "Walis Tingting", "Mop", "Dustpan",
    "Timba", "Palanggana", "Basin Plastic", "Tabo", "Water Dipper", "Hanger", "Sipit Clothespin",
    "Plastic Container", "Lock and Lock Container", "Tupperware", "Kaldero", "Kawali", "Frying Pan",
    "Plato", "Baso", "Kutsara", "Tinidor", "Kitchen Knife", "Chopping Board", "Peeler", "Can Opener",
    "Food Keeper", "Storage Box", "Laundry Basket", "Ironing Board", "Electric Fan Cover",
    "Dishwashing Rack", "Kitchen Tongs", "Ladle", "Thermos", "Water Jug", "Rice Container",
    "Shower Curtain", "Doormat", "Pillowcase", "Bedsheet Set", "Blanket", "Kumot", "Unan", "Towel", "Tuwalya")

# ------------------------------------------------------------------- hardware
combos("hardware", ["Boysen", "Davies", "Nation", "Rain or Shine", "Sycwin", "Welcoat"], [
    "Permacoat Latex", "Acrytex", "Quick Drying Enamel", "Flat Latex", "Semi Gloss Latex", "Paint Thinner",
    "Primer", "Elastomeric Paint"])
add("hardware", "Boysen Permacoat White", "Davies Sun and Rain", "Pioneer Epoxy", "Mighty Bond",
    "Vulcaseal", "Bostik Sealant", "Rugby Contact Cement", "Holcim Cement", "Republic Cement", "Eagle Cement",
    "Portland Cement 40kg", "Hollow Blocks CHB", "Deformed Bar 10mm", "Rebar 12mm", "Plywood Ordinary",
    "Marine Plywood", "Coco Lumber", "Good Lumber", "GI Wire", "Tie Wire", "Common Nails", "Concrete Nails",
    "Umbrella Nails", "Tekscrew", "Wood Screws", "Bolts and Nuts", "PVC Pipe Neltex", "Atlanta PVC Pipe",
    "PVC Elbow", "PVC Tee", "Faucet", "Shower Head", "HCG Toilet Bowl", "Lavatory", "P Trap", "Teflon Tape",
    "Firefly LED Bulb", "Omni LED Bulb", "Philips LED Bulb", "Akari LED Bulb", "Omni Extension Cord",
    "Royu Outlet", "Panasonic Switch", "THHN Wire Phelps Dodge", "Circuit Breaker", "Junction Box",
    "Electrical Tape", "Duct Tape", "Masking Tape", "Yale Padlock", "Door Knob", "Door Hinges",
    "Sandpaper", "Paint Brush", "Paint Roller", "Paint Tray", "Hammer", "Screwdriver Set", "Pliers",
    "Adjustable Wrench", "Stanley Tape Measure", "Makita Drill", "Bosch Grinder", "Cutting Disc",
    "Welding Rod", "GI Sheet", "Colorroof Sheet", "Gutter", "Silicone Sealant", "Ladder", "Wheelbarrow",
    "Shovel", "Pala", "Garden Hose", "Water Tank", "Tiles Mariwasa", "Tile Adhesive", "Grout",
    "Skim Coat", "Putty", "Lagari Saw", "Hacksaw", "Level Bar", "Chalk Line")

# ---------------------------------------------------------------- electronics
add("electronics", "Samsung Galaxy A15", "Samsung Galaxy S24", "iPhone 15", "iPhone 16", "Realme C55",
    "Xiaomi Redmi Note 13", "Oppo A78", "Vivo Y36", "Infinix Hot 40", "Tecno Spark 20", "Phone Charger",
    "USB Type C Cable", "Lightning Cable", "Power Bank Anker", "Power Bank Romoss", "Earphones",
    "Bluetooth Earbuds", "JBL Speaker", "Phone Case", "Tempered Glass", "Samsung Smart TV", "LG TV",
    "TCL Android TV", "Devant TV", "Hanabishi Electric Fan", "Asahi Electric Fan", "Standard Electric Fan",
    "Union Stand Fan", "Hanabishi Rice Cooker", "Kyowa Rice Cooker", "Imarflex Rice Cooker", "Air Fryer",
    "Microwave Oven", "Electric Kettle", "Condura Refrigerator", "Sharp Refrigerator", "Panasonic Refrigerator",
    "Carrier Aircon", "Koppel Aircon", "Kolin Aircon", "Washing Machine Twin Tub", "Flat Iron", "Hair Dryer",
    "Blender Oster", "Induction Cooker", "Gas Range", "Water Dispenser", "Router", "Pocket Wifi",
    "Prepaid Wifi Globe At Home", "SD Card", "USB Flash Drive", "Laptop Acer", "Laptop Asus", "Lenovo Laptop",
    "HP Printer", "Epson Ink", "Mouse", "Keyboard", "Monitor", "Flashlight", "Emergency Light",
    "Calculator Casio", "Smart Watch", "CCTV Camera")

# ------------------------------------------------------------------ furniture
add("furniture", "Mandaue Foam Mattress", "Uratex Foam", "Uratex Mattress", "Sofa Bed", "Monobloc Chair",
    "Plastic Table", "Dining Table Set", "Wardrobe Cabinet", "Bed Frame", "Double Deck Bed", "Office Chair",
    "Study Table", "Shoe Rack", "Bookshelf", "Curtains", "Kitchen Cabinet", "TV Rack", "Plastic Drawer",
    "Folding Bed", "Center Table", "Bean Bag", "Wall Clock", "Mirror", "Rattan Chair")

# --------------------------------------------------------------------- health
combos("health", ["Biogesic", "Bioflu", "Neozep", "Decolgen", "Medicol", "Alaxan", "Advil", "Tempra",
                  "Calpol", "Solmux", "Robitussin", "Tuseran", "Ascof", "Sinecod", "Kremil-S", "Diatabs",
                  "Loperamide", "Dolfenal", "Ponstan", "Allerkid", "Virlix", "Claritin", "Cetirizine",
                  "Paracetamol", "Ibuprofen", "Mefenamic Acid", "Amoxicillin", "Cefalexin", "Losartan",
                  "Amlodipine", "Metformin", "Atorvastatin", "Simvastatin", "Omeprazole", "Salbutamol",
                  "Carbocisteine", "Ambroxol", "Phenylephrine", "Domperidone", "Cotrimoxazole",
                  "Azithromycin", "Co-Amoxiclav", "Metoprolol", "Clopidogrel", "Aspirin"],
       ["Tablet", "Capsule", "500mg"])
add("health", "Tempra Syrup", "Calpol Suspension", "Solmux Syrup", "Ventolin Inhaler", "Ventolin Nebule",
    "Enervon", "Enervon Z+", "Centrum", "Stresstabs", "Myra E", "Fern-C", "Cherifer", "Appebon", "Propan TLC",
    "Revicon", "Clusivol", "Growee", "Nutrilin", "Ceelin Syrup", "Poten-Cee", "Immunpro", "Sodium Ascorbate",
    "Ferrous Sulfate", "Folic Acid", "Calcium Carbonate", "Multivitamins", "Lagundi Tablet", "Tiger Balm",
    "Efficascent Oil", "Katinko", "Vicks VapoRub", "Salonpas", "Band-Aid", "Betadine", "Hydrogen Peroxide",
    "Gauze Pad", "Micropore Tape", "Face Mask", "Surgical Mask", "KN95 Mask", "Thermometer Digital",
    "BP Monitor", "Glucometer", "Glucose Test Strips", "Insulin", "Insulin Syringe", "Syringe 3cc",
    "Nebulizer Kit", "Oxygen Tank Refill", "Pregnancy Test", "Eye Drops", "Visine", "Ointment",
    "Antibiotic Ointment", "Oral Rehydration Salts", "Hydrite", "Erceflora", "Dulcolax", "Senokot",
    "Gaviscon", "Maalox", "Imodium", "Buscopan", "Kremil-S Advance", "Neozep Forte", "Bioflu Non-Drowsy",
    "Consultation Fee", "Laboratory Fee", "Check-up Fee", "Dental Cleaning", "Tooth Extraction", "X-Ray",
    "Blood Test CBC", "Urinalysis", "Vaccine Flu", "Eyeglasses", "Contact Lens")

# ------------------------------------------------------------------- shopping
combos("shopping", ["Bench", "Penshoppe", "Uniqlo", "H&M", "Zara", "Cotton On", "Kamiseta", "Folded and Hung",
                    "Human", "Oxygen", "Regatta", "Giordano", "Bayo", "Plains and Prints", "Terranova"], [
    "T-Shirt", "Polo Shirt", "Jeans", "Shorts", "Dress", "Blouse", "Jacket", "Hoodie"])
add("shopping", "Levis 501 Jeans", "Wrangler Jeans", "Lee Jeans", "Havaianas Slippers", "Ipanema Slippers",
    "Islander Slippers", "Nike Air Force 1", "Nike Running Shoes", "Adidas Superstar", "Converse Chuck Taylor",
    "Vans Old Skool", "World Balance Shoes", "School Shoes Black", "Gibi Shoes", "Rubber Shoes", "Sandals",
    "Socks 3 Pairs", "Hanes Briefs", "Jockey Underwear", "Bench Body Boxer", "Bra", "Panty", "Sando",
    "Pajama", "Skirt", "Cap", "Belt", "Jansport Backpack", "Shoulder Bag", "Wallet", "Sunglasses",
    "Casio Watch", "School Uniform", "PE Uniform", "Barong Tagalog", "Filipiniana Dress", "Swimsuit",
    "Rain Jacket", "Umbrella", "Payong")

# --------------------------------------------------------------------- school
combos("school", ["Veco", "Orions", "Corona", "Cattleya"], ["Notebook", "Spiral Notebook", "Composition Notebook"])
add("school", "Bond Paper Short", "Bond Paper Long", "Bond Paper A4", "Hard Copy Bond Paper", "Yellow Pad",
    "Intermediate Pad", "Grade 1 Pad", "Panda Ballpen", "HBW Ballpen", "Pilot G-Tech", "Faber-Castell Ballpen",
    "Mongol Pencil", "Crayola Crayons", "Crayons 16 Colors", "Coloring Pencils", "Ruler 12 Inch", "Scissors",
    "Elmer's Glue", "Glue Stick", "Plastic Folder", "Expanding Envelope", "Brown Envelope", "Manila Paper",
    "Cartolina", "Construction Paper", "Index Cards", "Correction Tape", "Stabilo Highlighter",
    "Pentel Marker", "Whiteboard Marker", "Stapler", "Staple Wire", "Paper Clips", "Scientific Calculator",
    "Clear Book", "Sharpener", "Eraser", "Art Paper", "Watercolor", "School Bag", "Lunch Box",
    "Tuition Fee", "Miscellaneous Fee", "School ID", "Photocopy Notes", "Module Printing")

# ----------------------------------------------------------------------- pets
combos("pets", ["Pedigree", "Vitality", "Special Dog", "Aozi", "Royal Canin", "Top Breed", "Holistic",
                "Smartheart", "Beefpro", "Nutrichunks"], ["Dog Food Adult", "Puppy Food", "Dog Food 1kg"])
combos("pets", ["Whiskas", "Special Cat", "Friskies", "Me-O", "Royal Canin", "Smartheart"], [
    "Cat Food Adult", "Kitten Food", "Wet Cat Food Pouch"])
add("pets", "Cat Litter Bentonite", "Cat Litter Sand", "Dog Shampoo Madre de Cacao", "Bearing Tick and Flea",
    "Nexgard", "Frontline", "Bravecto", "Pet Vitamins", "Dog Collar", "Dog Leash", "Pet Bowl", "Chew Toy",
    "Dentastix", "Pet Crate", "Vet Consultation", "Pet Grooming", "Anti Rabies Vaccine", "Deworming Pet",
    "Fish Food", "Bird Seeds")

# --------------------------------------------------------------------- leisure
add("leisure", "SM Cinema Ticket", "Ayala Cinema Ticket", "Movie Ticket", "Concert Ticket", "Steam Wallet",
    "Codashop Diamonds", "Google Play Credits", "PlayStation 5 Game", "Nintendo Switch Game", "Lego Set",
    "Hot Wheels", "Barbie Doll", "Board Game", "Playing Cards", "Fully Booked Book", "National Book Store Novel",
    "Gym Membership", "Anytime Fitness", "Molten Basketball", "Spalding Basketball", "Yonex Badminton Racket",
    "Shuttlecock", "Swimming Pool Entrance", "Resort Entrance Fee", "Enchanted Kingdom Ticket",
    "Star City Ticket", "Bowling", "Karaoke Room", "Timezone Card Load", "Museum Ticket", "Zoo Ticket",
    "Ocean Park Ticket", "Bike", "Fishing Rod", "Camping Tent", "Video Game", "Tokens Arcade")

# ------------------------------------------------------------------- transport
add("transport", "Angkas Ride", "JoyRide", "Move It", "Jeepney Fare", "Tricycle Fare", "Bus Fare",
    "LRT Fare", "MRT Fare", "Beep Card Load", "Autosweep RFID Load", "Easytrip RFID Load", "Toll Fee",
    "Parking Fee", "Petron Blaze 100", "Petron XCS", "Petron Xtra Advance", "Petron Turbo Diesel",
    "Shell V-Power", "Shell FuelSave Diesel", "Caltex Platinum", "Caltex Silver", "Seaoil Extreme 95",
    "Seaoil Exceed Diesel", "Phoenix Super", "Unioil Euro 5", "Cleanfuel Unleaded", "Premium Gasoline",
    "Unleaded Gasoline", "Petron Sprint 4T Oil", "Shell Advance Oil", "Motor Oil", "Car Wash", "Change Oil",
    "Goodyear Tire", "Vulcanizing", "P2P Bus", "Cebu Pacific Ticket", "PAL Ticket", "AirAsia Ticket",
    "2GO Ferry Ticket", "Ferry Fare", "LTO Registration", "Drivers License Renewal", "UV Express Fare",
    "Taxi Fare", "Grab Bike")

# ----------------------------------------------------------------------- bills
add("bills", "Meralco Bill", "Maynilad Bill", "Manila Water Bill", "PLDT Home Fiber", "Globe At Home Bill",
    "Converge Fiber", "Sky Fiber", "Sky Cable", "Cignal Load", "Smart Load", "Globe Load", "TM Load",
    "TNT Load", "DITO Load", "GOMO Data", "Smart Giga 99", "Globe Go 90", "Pag-IBIG Contribution",
    "PhilHealth Contribution", "SSS Loan Payment", "House Rent", "Condo Association Dues", "HOA Dues",
    "Sun Life Premium", "Insurance Premium", "Loan Payment", "Credit Card Payment", "Electric Bill",
    "Water Bill", "Internet Bill", "Cable TV Bill", "Postpaid Plan", "YouTube Premium", "Disney Plus",
    "Viu Premium", "iCloud Storage")

# -------------------------------------------------------------------- services
add("services", "Haircut", "Barber", "Rebond", "Hair Color Service", "Hair Treatment", "Manicure",
    "Pedicure", "Foot Spa", "Massage", "Hilot", "Laundry Wash Dry Fold", "Dry Cleaning", "Tailoring",
    "Shoe Repair", "Cellphone Repair", "Aircon Cleaning", "Pest Control", "Delivery Fee", "Service Fee",
    "Notarial Fee", "Photocopy", "Printing Service", "ID Photo", "LBC Shipping", "J&T Express", "Lalamove",
    "Ninja Van", "Courier Fee", "Plumbing Service", "Electrician", "Carpentry Labor", "Cleaning Service",
    "Babysitter", "Tutorial Fee", "Remittance Fee", "Palawan Express", "Cebuana Lhuillier", "Bills Payment Fee")

seen = set()
unique = []
for text, category in rows:
    key = text.lower()
    if key not in seen:
        seen.add(key)
        unique.append((text, category))

with open(OUT, "w", newline="", encoding="utf-8") as f:
    f.write("# Round 3: deeper Philippine coverage (see gen_seed_ph3.py for sources).\n")
    w = csv.writer(f, lineterminator="\n")
    w.writerow(["text", "category"])
    w.writerows(unique)
print(f"wrote {len(unique)} items to {os.path.relpath(OUT)}")
