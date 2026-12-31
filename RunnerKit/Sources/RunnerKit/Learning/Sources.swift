/// Where the plans and the advice come from. Numbers with no study behind them are marked as guesses in GuidanceSettings.
extension Source {
    static let vo2Max = [
        Source(claim: "Fitness and heart health: a link, not proof", name: "Review covering 20.9 million observations", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC11103301"),
        Source(claim: "What limits VO2 max", name: "University of New Mexico", url: "https://www.unm.edu/~rrobergs/478LimitingFactorsReview.pdf"),
        Source(claim: "Easy running and intervals both raise it", name: "Review of 28 trials in Sports Medicine", url: "https://link.springer.com/10.1007/s40279-015-0365-0"),
        Source(claim: "The 4 x 4 session, how hard it should feel, and who should see a doctor first", name: "Norwegian University of Science and Technology", url: "https://www.ntnu.edu/cerg/advice"),
        Source(claim: "What 7 or 8 out of 10 means", name: "Centers for Disease Control and Prevention", url: "https://www.cdc.gov/physical-activity-basics/measuring/"),
        Source(claim: "How a Watch estimates VO2 max, and how far off it can be", name: "Apple", url: "https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf"),
    ]

    static let breathWork = [
        Source(claim: "What limits VO2 max", name: "Bassett and Howley, Medicine & Science in Sports & Exercise, 2000", url: "https://www.unm.edu/~rrobergs/478LimitingFactorsReview.pdf"),
        Source(claim: "Breathing devices: no clear rise in VO2 max across five studies", name: "Fernández-Lázaro and others, Int. J. of Environmental Research and Public Health, 2021", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC8297193/"),
        Source(claim: "Breathing training and better time trials in healthy people", name: "Illi and others, Sports Medicine, 2012", url: "https://link.springer.com/doi/10.1007/BF03262290"),
        Source(claim: "Breathing training and better time trials in athletes", name: "Review of 21 trials, Journal of Strength and Conditioning Research, 2013", url: "https://pubmed.ncbi.nlm.nih.gov/22836606/"),
        Source(claim: "16 runners, with and without breathing drills", name: "Wolff, Sherman and Horswill, Sports, 2025", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC11860393/"),
        Source(claim: "48 runners who all did breathing training", name: "Lee and Kim, Bioengineering, 2026", url: "https://www.mdpi.com/2306-5354/13/1/11"),
        Source(claim: "Breath holds: no clear change in VO2 max across four studies", name: "de Asís-Fernández and others, Frontiers in Physiology, 2022", url: "https://www.frontiersin.org/articles/10.3389/fphys.2022.964144/full"),
        Source(claim: "The danger of breath holds in water", name: "Australian Institute of Sport", url: "https://www.ausport.gov.au/ais/position_statements/breath-hold-training"),
    ]

    static let moves = [
        Source(claim: "Moving stretches before, held stretches of 20 to 45 seconds after", name: "Hospital for Special Surgery", url: "https://www.hss.edu/health-library/move-better/static-dynamic-stretching"),
        Source(claim: "Warm up and cool down with 5 to 10 minutes of walking", name: "Mayo Clinic", url: "https://www.mayoclinic.org/healthy-lifestyle/fitness/in-depth/exercise/art-20045517"),
    ]

    static let shortRuns = [
        Source(claim: "How little exercise keeps endurance", name: "Spiering and others, Journal of Strength and Conditioning Research, 2021", url: "https://pubmed.ncbi.nlm.nih.gov/33629972"),
        Source(claim: "Several short sessions or one long one", name: "Murphy and others, Sports Medicine, 2019", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC6745307"),
    ]

    static let kindsOfRuns = [
        Source(claim: "Short bursts and 5K times in 160 recreational runners", name: "Gliemann and others, 2015", url: "https://pubmed.ncbi.nlm.nih.gov/25439558/"),
        Source(claim: "How to do a play run, with 3 to 5 landmarks", name: "Cleveland Clinic", url: "https://health.clevelandclinic.org/fartlek-run"),
        Source(claim: "Downhill running lands harder", name: "Gottschall and Kram, 2005", url: "https://pubmed.ncbi.nlm.nih.gov/15652542/"),
    ]

    static let stretching = [
        Source(claim: "Moves to do before a run", name: "Yale Medicine", url: "https://www.yalemedicine.org/news/how-to-stretch-before-run"),
        Source(claim: "Stretching and leg injuries in runners", name: "Cochrane review", url: "https://www.cochrane.org/evidence/CD001256_interventions-preventing-lower-limb-soft-tissue-injuries-runners"),
        Source(claim: "How long a held stretch can be before it weakens muscles", name: "Review in PubMed Central", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7857312"),
    ]

    static let strength = [
        Source(claim: "Slow, controlled strength work at least twice a week", name: "Hospital for Special Surgery", url: "https://www.hss.edu/health-library/move-better/strength-training-for-runners"),
        Source(claim: "Exercises for runners, and stopping with one or two left in you", name: "UNC Health", url: "https://healthtalk.unchealthcare.org/?p=15240"),
        Source(claim: "Strength work and running injuries: no clear benefit so far", name: "Review of 9 trials", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC11127851"),
    ]

    static let coolDown = [
        Source(claim: "What cooling down does and doesn't do", name: "Van Hooren and Peake, Sports Medicine, 2018", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC5999142"),
        Source(claim: "5 to 10 minutes, and more important after intense exercise", name: "Houston Methodist Hospital", url: "https://www.houstonmethodist.org/blog/articles/2025/sep/if-youre-not-cooling-down-after-a-workout-you-should-be-heres-how-to-get-it-done/"),
        Source(claim: "Why runners can collapse after stopping, and walking 10 to 15 minutes", name: "University of Utah Health", url: "https://healthcare.utah.edu/healthfeed/2024/08/why-runners-sometimes-collapse-post-race-and-how-recover-safely"),
        Source(claim: "At least 3 minutes, longer after intervals", name: "Cleveland Clinic", url: "https://health.clevelandclinic.org/why-you-shouldnt-skip-cool-down-exercises"),
    ]

    static let zones = [
        Source(claim: "Estimating your highest heart rate, and how far off it can be", name: "Study by the University of Colorado", url: "https://webs.um.es/jlyuste/documts/tanaka.pdf"),
        Source(claim: "The talk test", name: "Centers for Disease Control and Prevention", url: "https://www.cdc.gov/physical-activity-basics/measuring/"),
        Source(claim: "How each zone feels", name: "Houston Methodist Hospital", url: "https://www.houstonmethodist.org/blog/articles/2025/oct/how-heart-rate-zones-can-help-maximize-your-workouts/"),
        Source(claim: "Another way to count zones, with different numbers", name: "Cleveland Clinic", url: "https://health.clevelandclinic.org/exercise-heart-rate-zones-explained"),
        Source(claim: "Why the same zone can feel different to two people", name: "Study of 50 cyclists", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC11986187/"),
        Source(claim: "Is zone 2 the best intensity? The evidence is mixed", name: "2025 review", url: "https://pubmed.ncbi.nlm.nih.gov/40560504/"),
        Source(claim: "Beta blockers and heart rate during exercise", name: "Mayo Clinic", url: "https://www.mayoclinic.org/diseases-conditions/high-blood-pressure/expert-answers/beta-blockers/faq-20058369"),
    ]

    static let shoes = [
        Source(claim: "The usual 300 to 500 miles, and signs of wear", name: "PeaceHealth, a hospital system", url: "https://www.peacehealth.org/healthy-you/have-you-checked-condition-your-running-shoes"),
        Source(claim: "Why that range doesn't fit everyone", name: "OrthoCarolina, an orthopedic clinic", url: "https://www.orthocarolina.com/blog/when-should-i-change-my-running-shoes"),
        Source(claim: "What research does and doesn't know about worn shoes and injuries", name: "Review in PubMed Central", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7740063"),
    ]

    static let heat = [
        Source(claim: "The heat index, its limits, and what full sun adds", name: "National Weather Service", url: "https://www.weather.gov/ama/HeatIndex"),
        Source(claim: "Exercising in hot weather, getting used to it, and warning signs", name: "Mayo Clinic", url: "https://newsnetwork.mayoclinic.org/discussion/mayoqahot-weather-exercise/"),
        Source(claim: "Heat makes exercise tiring sooner", name: "American College of Sports Medicine", url: "https://pubmed.ncbi.nlm.nih.gov/17473783/"),
        Source(claim: "Too little sleep makes exercise feel harder", name: "2025 review in Frontiers in Physiology", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC11996801"),
    ]

    static let all = moves + [
        Source(claim: "10K plan: three runs a week, up to 9 km", name: "University of Sussex", url: "https://www.sussex.ac.uk/about/documents/10k-beginner-sussex-training-guide.pdf"),
        Source(claim: "Half marathon plan: 12 weeks, with walking allowed", name: "University of Cincinnati", url: "https://uc.edu/content/dam/refresh/campus-rec/things-to-do/fitness/UC%20CAMPUS%20RECREATION%20HALF%20MARATHON%20TRAINING%20PLAN.pdf"),
        Source(claim: "Marathon plan: four runs a week for beginners", name: "Brigham Young University", url: "https://magazine.byu.edu/article/ask-an-expert-how-to-train-for-a-marathon/"),
        Source(claim: "Marathon rest, and seeing a doctor first", name: "Mass General Brigham, a Harvard teaching hospital system", url: "https://www.massgeneralbrigham.org/en/health-wellness/marathon-training-plan"),
        Source(claim: "Longest marathon training run", name: "Study led by Erasmus University", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7496388"),
        Source(claim: "The 10 percent limit on a single run", name: "Study led by Aarhus University", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC12421110"),
        Source(claim: "Injuries in female and male runners", name: "Review in Sports Medicine", url: "https://link.springer.com/article/10.1007/s40279-020-01412-7"),
        Source(claim: "Age and running injuries", name: "Study in PubMed Central", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC7856562/"),
        Source(claim: "Balance and strength from age 65", name: "World Health Organization guidelines", url: "https://bjsm.bmj.com/content/54/24/1451"),
        Source(claim: "Missed periods and stress fractures", name: "Children's Hospital of Philadelphia", url: "https://www.chop.edu/news/health-tip/connection-between-diet-periods-and-stress-fractures-female-athletes"),
        Source(claim: "Eating and drinking after a run", name: "Mayo Clinic", url: "https://www.mayoclinic.org/healthy-lifestyle/fitness/in-depth/exercise/art-20045506"),
        Source(claim: "Carbs before and during longer runs", name: "Utah State University Extension", url: "https://extension.usu.edu/nutrition/research/prioritizing-carbohydrates-a-guide-for-endurance-runners.php"),
        Source(claim: "Trying race food in training first", name: "University Hospitals, Cleveland", url: "https://www.uhhospitals.org/Healthy-at-UH/articles/2021/08/water-carbs-and-race-day-eating-what-endurance-athletes-should-know"),
        Source(claim: "Starting a race slower and keeping an even pace", name: "Anglia Ruskin University", url: "https://www.anglia.ac.uk/news/how-to-run-your-next-marathon-like-a-pro"),
        Source(claim: "Water is enough for up to an hour", name: "Ohio State University Extension", url: "https://livesmartohio.osu.edu/?p=6604"),
        Source(claim: "Drinking too much on very long runs", name: "Harvard Gazette, on a McLean Hospital study", url: "https://news.harvard.edu/gazette/story/2007/05/too-much-water-can-be-life-threatening-for-marathoners/"),
        Source(claim: "Signs of eating too little", name: "University of Rochester Medical Center", url: "https://www.urmc.rochester.edu/news/publications/health-matters/reds-underfueling-athletes"),
        Source(claim: "Being kind to yourself after a setback", name: "University of Manitoba survey of 105 adults", url: "https://self-compassion.org/wp-content/uploads/2019/09/Semenchuk2018.pdf"),
        Source(claim: "Heart risk in long races", name: "Emory University", url: "https://news.emory.edu/stories/2025/03/preventable-cardiac-deaths-during-marathons-are-down-emory-study-finds"),
    ]
}
