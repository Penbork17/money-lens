#!/usr/bin/env python3
"""Move seed items into the categories added in the 17-category taxonomy.

Before: `shopping` mixed clothes with toys, school supplies, pet items and
home decor; `services` mixed salons and repairs with bills, load, fares,
tuition and tickets. Each move below is an explicit item list (not a
pattern) so the change is reviewable line by line. Idempotent.
"""
import csv
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SEED = os.path.join(HERE, "seed_items.csv")

MOVES = {
    "leisure": """Doll;Barbie Doll;Action Figure;Toy Car;Toy Truck;Lego Blocks;Building Blocks;
        Puzzle;Board Game;Chess Set;Rubik's Cube;Yo-yo;Spinning Top;Marbles;Jackstone;Kite;
        Basketball;Soccer Ball;Volleyball;Football;Badminton Racket;Tennis Racket;
        Ping Pong Paddle;Jump Rope;Hula Hoop;Frisbee;Water Gun;Toy Gun;Toy Blaster;Stuffed Toy;
        Teddy Bear;Plush Toy;Toy Train;Toy Piano;Toy Guitar;Toy Kitchen;Play Dough;Slime;
        Bubble Wand;Playhouse;Toy Robot;RC Car;Drone Toy;Fidget Toy;Playing Cards;Uno Cards;
        Game Load;Mobile Legends Diamonds;Roblox Credits;Steam Wallet;Google Play Card;
        iTunes Card;Hotel Booking;Resort Fee;Entrance Fee;Movie Ticket;Cinema;Concert Ticket;
        Event Ticket;Theme Park;Museum Fee;Gym Membership;Fitness Membership;Yoga Class;
        Zumba Class;Dance Class;Swimming Lesson""",
    "school": """Notebook;Pad Paper;Intermediate Pad;Yellow Pad;Ballpoint Pen;Gel Pen;
        Fountain Pen;Pencil;Pencil Case;Mechanical Pencil;Eraser;Sharpener;Ruler;Protractor;
        Compass;Crayon;Coloring Book;Watercolor;Paint Set;Marker;Highlighter;Correction Tape;
        Correction Fluid;Stapler;Staple Wire;Binder;Folder;Envelope;Expanding Envelope;
        Clipboard;Whiteboard;Chalk;Chalkboard;Glue Stick;Art Paper;Construction Paper;
        Cardboard;Illustration Board;Cartolina;Manila Paper;Graph Paper;Tracing Paper;Sticker;
        Name Tag;ID Lace;School ID;Pencil Box;Bond Paper;Sticky Notes;Calculator;
        Scientific Calculator;Desk Calculator;Tuition Fee;School Fee;Tutorial Service;
        Review Center;Short Course;Seminar Fee;Workshop Fee;Xerox;Photocopy;
        Document Printing;Computer Printing;Laminating;Book Binding""",
    "pets": """Pet Food;Dog Food;Cat Food;Pedigree Dog Food;Whiskas Cat Food;Pet Treats;
        Dog Treats;Cat Treats;Dog Collar;Cat Collar;Leash;Harness;Pet Shampoo;Pet Soap;
        Litter Box;Cat Litter;Pet Bowl;Pet Toy;Pet Cage;Bird Cage;Fish Food;Pet Vitamins""",
    "furniture": """Photo Frame;Picture Frame;Wall Clock;Alarm Clock;Desk Clock;Wall Art;
        Poster;Painting;Flower Vase;Figurine;Ornament;Wind Chime;Candle Holder;Lantern;
        String Lights;Decorative Light;Night Light;Mirror;Full Length Mirror;Wall Mirror;
        Cork Board;Bulletin Board;Pin Board;Fridge Magnet;Key Holder;Wall Hook;Coasters;
        Placemat;Table Runner;Tablecloth;Curtain Tie;Curtain Rod;Wallpaper;Wall Sticker;
        Wall Decal""",
    "household": """Eco Bag;Reusable Bag;Water Bottle""",
    "bills": """Cellphone Load;Prepaid Load;E-load;Globe Load;Smart Load;Sun Load;TNT Load;
        TM Load;GOMO Load;DITO Load;Data Promo;Mobile Data;Unli Data;Wifi Load;Internet Load;
        Cable TV Subscription;Cignal Subscription;Sky Cable;Internet Subscription;
        Converge ICT;PLDT Fibr;Globe Broadband;DSL Internet;Postpaid Plan;Prepaid Wifi;
        Netflix Subscription;Spotify Subscription;Disney Plus;YouTube Premium;
        Stream Subscription;Electric Bill;Meralco Bill;Water Bill;Maynilad Bill;
        Manila Water Bill;Internet Bill;Phone Bill;Credit Card Payment;Loan Payment;
        SSS Contribution;Pag-IBIG Contribution;PhilHealth Contribution;Tax Payment;
        BIR Payment;Association Dues;Condo Dues;HOA Dues;House Rent;Office Rent;
        Insurance Premium;Health Insurance;Car Insurance;Life Insurance;Gasul""",
    "transport": """Parking Fee;Toll Fee;RFID Load;Easytrip;Autosweep;Taxi Fare;Grab Ride;
        Angkas;Joyride;Tricycle Fare;Jeepney Fare;Bus Fare;MRT Fare;LRT Fare;PNR Fare;
        Ferry Fare;Boat Fare;Airfare;Plane Ticket;Change Oil;Vulcanizing;Tire Repair;
        Car Wash;PMS Service;Tune Up;Wheel Alignment""",
    "electronics": """Pocket Wifi""",
}


def main():
    target = {}
    for category, names in MOVES.items():
        for name in names.split(";"):
            name = " ".join(name.split())
            if name:
                assert name.lower() not in target, f"listed twice: {name}"
                target[name.lower()] = category
    with open(SEED, newline="") as f:
        rows = list(csv.DictReader(f))
    moved, found = 0, set()
    for r in rows:
        key = r["text"].strip().lower()
        if key in target:
            found.add(key)
            if r["category"] != target[key]:
                r["category"] = target[key]
                moved += 1
    missing = sorted(set(target) - found)
    with open(SEED, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["item_id", "text", "category"])
        w.writeheader()
        w.writerows(rows)
    print(f"moved {moved}; not in seed: {missing}")


if __name__ == "__main__":
    main()
