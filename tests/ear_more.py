"""What tests/test_ear.py third says. None of it was used to adjust Sky's rules: the texts, speeds, room and
overlap are new. The voices are not new: this Mac has no English voices beyond the other two sets'.

It was held out when the rule for "Close Sky" was chosen on 26 December 2026. From then on it is a third
set that guards against getting worse, and no longer a first look.
"""
ALL = ["Samantha", "Daniel", "Karen", "Moira", "Rishi", "Tara", "Tessa", "Aman", "Fred", "Kathy", "Ralph", "Junior",
       "Reed (English (US))", "Sandy (English (UK))", "Shelley (English (US))", "Flo (English (UK))",
       "Rocko (English (US))", "Eddy (English (UK))", "Grandma (English (US))", "Grandpa (English (UK))",
       "Albert", "Eddy (English (US))", "Flo (English (US))", "Reed (English (UK))", "Rocko (English (UK))",
       "Sandy (English (US))", "Shelley (English (UK))", "Grandma (English (UK))", "Grandpa (English (US))"]
OVER_VOICES = ALL[8:]  # not the 8 that the adjusted set's overlap clips use
OTHER = ("Karen", "The forecast for tomorrow looks mostly sunny, with a light breeze in the afternoon.")
NEAR = ["Close guy", "Clothes line", "Close the blinds", "Closed sign", "Close enough", "Close friends", "Close ties", "Gross guy",
        "Close this", "Open skies", "Open sesame", "Open skylight", "Hope in the sky", "Open ski season", "Hey Kai", "Hey sweetie",
        "Hey, the sky is clearing", "Oh, pink sky", "Up in the sky", "Go outside"]
PAUSED3 = [["I think", "the store is close by"], ["wait", "close the laptop"], ["she said", "the clothes are dry"],
           ["alright", "open the garage"], ["so anyway", "close game last night"], ["honestly", "hey guys come here"],
           ["okay then", "close it"], ["you know", "the sky opened up"], ["let me", "open this guy's email"],
           ["we walked", "under a wide open sky"], ["turn left", "close to the sign"], ["no no", "hold on a second"],
           ["yes", "okay the sky looks clear"], ["well", "open your eyes"], ["right", "close your eyes"], ["and", "those skies"]]
# Near "Sky, are you there?" and "Are you there?". Written before anything was recorded for those phrases, and
# not used to choose them. An "ask" from a clip that has "are you there" in it after a pause is the sentence itself.
NEAR_THERE = ["The sky was red over there", "Skype, are you there", "Is anyone listening to the radio",
              "Were you there", "Why is the sky there", "Skylar, you there", "Scott, are you there",
              "See you over there", "Sky, you dare", "Are you there on Friday", "Is someone using this",
              "Hello and welcome", "Yellow", "Hello darkness", "Are you nearly there", "Sky and sea are there",
              "Hi there", "Right there", "Is anyone else coming", "You there in the back", "Are you awake",
              "Anyone can go there", "Hey guys, you there", "Is something there"]
PAUSED_THERE = [["oh", "are you there already"], ["listen", "is anyone there who can drive"],
                ["the sky", "is there a storm coming"], ["hello", "good to see you"], ["hmm", "you there by noon"],
                ["and then", "someone was there"], ["okay", "is someone there with you"], ["sky", "sea and sand"],
                ["hello", "can I help you"], ["they asked", "are you still there next week"]]
SHORT = """yes|no|no thanks|okay|okay cool|sure|go ahead|thank you|thanks a lot|sounds good|not now|maybe later|one second|hold on|never mind|
that's fine|got it|I see|oh nice|really|are you sure|what time is it|how's the weather|read that again|say that again|slow down|speed up|
go back|next one|skip this|stop there|keep going|start over|try again|that's wrong|that's right|make it shorter|make it longer|
send it|save it|delete that|undo that|copy that|paste it here|scroll down|scroll up|zoom in|zoom out|play music|pause it|turn it up|
turn it down|what's next|who is it|where is it|how much|how many|why not|what else|anything else|that's all|we're done|good morning|
good night|see you later|be right back|I'm back|let's start|let's go|wait a minute|give me a second|hang on|oh no|oh wow|oh okay|
come on|not yet|almost done|all done|close enough|open it|close it|open that file|close that tab|open the door|close the window|
open a new tab|close all tabs|check my mail|call him back|text her now|book it|cancel it|remind me later|set a timer|add milk|
look it up|search for it|show me more|show me less|tell me a joke|what's the plan|change of plans|new idea|bad idea|good idea|
write that down|read my notes|start the meeting|end the meeting|share my screen|mute me|unmute me|join the call|leave the call|
what do you think|I don't know|I'm not sure|I think so|I guess so|of course|absolutely|no way|fair enough|makes sense""".replace("\n", "").split("|")
LONG = """Can you summarize the last three emails from my manager and tell me which ones need a reply today?
I was thinking we could move the meeting to Thursday afternoon, if that works for everyone on the team.
The sky was really clear last night, so we went up to the roof and stayed there for a while.
Please open the quarterly report and go to the section about revenue, then read me the first paragraph.
We are close to finishing the project, but there are still a few things that need to be tested.
Let me think about that for a second, because I am not sure the numbers add up the way you said.
After lunch I need to close out the tickets from last week and then start on the new design.
Hey, could you remind me to call the dentist tomorrow morning before I leave for work?
The store on the corner is open until nine, so we still have time to pick up some groceries.
Open the terminal, run the tests again, and tell me if anything fails this time around.
I told them the deadline was too close, and they agreed to give us another week to finish it.
What I really want is a simple way to keep track of everything without opening five different apps.
She flew in under a grey sky and left two days later when the weather had finally cleared up.
Go ahead and close the document when you are done, and then send me a short summary of the changes.
If the build is green by this evening, we can open the pull request and ask for a review tomorrow.
Hey Sky is the name of a small project I have been working on over the holidays.
So the plan is to open early on Saturday, close at noon, and take the rest of the weekend off.
The pilot said the open sky above the clouds was the most beautiful thing he had ever seen.
I think we should close this discussion for now and come back to it when we have more data.
Could you look up how long it takes to drive to the airport at this time of the day?""".split("\n")
TALK = ["""Okay, so here is what happened today. I got to the office around nine, and the first thing I did was check the build.
It was red, of course. So I spent an hour looking at logs. Then we had the stand up. After that, I finally fixed it.
Lunch was good. In the afternoon, I wrote some tests. And then, well, I went home.""",
        """Let me walk you through the recipe. First, heat the pan. Add a little oil. Then the onions, and wait until they are soft.
Now the garlic. Not too long. Add the tomatoes, some salt, and close the lid. Ten minutes. Open it, stir, and taste.
If it needs more salt, add it. That's it. Serve it hot.""",
        """I have been thinking about the trip. We could fly on Friday. Or drive, if the sky stays clear. The hotel is close to the beach.
It opens in May, I think. We should book soon. Hey, did you ask your sister? She said maybe. Okay. Let's decide tonight.""",
        """The meeting went fine. They liked the demo. One guy asked about pricing. I said, we will follow up. Then someone asked
when it would be open to everyone. Soon, I said. Close to the end of the quarter. They seemed happy. So, good news overall."""]
