class_name BrandIcons
extends RefCounted
## The broadcast UI's icons: one family, one style (Google Material Symbols,
## "Sharp", filled, 48 px design grid; Apache License 2.0, see
## assets/ui/icons/LICENSE-material-symbols.txt). Path data lives here (not as
## .svg files) so exported builds can rasterize them at any size and color.
## texture(name, color, px): a cached Texture2D. Colors come from Brand only.

const VIEWBOX := "0 -960 960 960"
const PATHS := {
	"home": "M160-120v-480l320-240 320 240v480H560v-280H400v280H160Z",
	"play": "M320-203v-560l440 280-440 280Z",
	"back": "M561-240 320-481l241-241 43 43-198 198 198 198-43 43Z",
	"next": "M530-481 332-679l43-43 241 241-241 241-43-43 198-198Z",
	"lock": "M160-80v-554h130v-96q0-78.85 55.61-134.42Q401.21-920 480.11-920q78.89 0 134.39 55.58Q670-808.85 670-730v96h130v554H160Zm320.17-200q31.83 0 54.33-22.03T557-355q0-30-22.67-54.5t-54.5-24.5q-31.83 0-54.33 24.5t-22.5 55q0 30.5 22.67 52.5t54.5 22ZM350-634h260v-96q0-54.17-37.88-92.08-37.88-37.92-92-37.92T388-822.08q-38 37.91-38 92.08v96Z",
	"warning": "m40-120 440-760 440 760H40Zm444.18-117q12.82 0 21.32-8.68 8.5-8.67 8.5-21.5 0-12.82-8.68-21.32-8.67-8.5-21.5-8.5-12.82 0-21.32 8.68-8.5 8.67-8.5 21.5 0 12.82 8.68 21.32 8.67 8.5 21.5 8.5ZM454-348h60v-224h-60v224Z",
	"info": "M453-280h60v-240h-60v240Zm26.98-314q14.02 0 23.52-9.2T513-626q0-14.45-9.48-24.22-9.48-9.78-23.5-9.78t-23.52 9.78Q447-640.45 447-626q0 13.6 9.48 22.8 9.48 9.2 23.5 9.2Zm.29 514q-82.74 0-155.5-31.5Q252-143 197.5-197.5t-86-127.34Q80-397.68 80-480.5t31.5-155.66Q143-709 197.5-763t127.34-85.5Q397.68-880 480.5-880t155.66 31.5Q709-817 763-763t85.5 127Q880-563 880-480.27q0 82.74-31.5 155.5Q817-252 763-197.68q-54 54.31-127 86Q563-80 480.27-80Z",
	"check": "M378-246 154-470l43-43 181 181 384-384 43 43-427 427Z",
	"close": "m249-207-42-42 231-231-231-231 42-42 231 231 231-231 42 42-231 231 231 231-42 42-231-231-231 231Z",
	"plus": "M450-450H200v-60h250v-250h60v250h250v60H510v250h-60v-250Z",
	"minus": "M200-450v-60h560v60H200Z",
	"up": "m280-400 200-201 200 201H280Z",
	"down": "M480-360 280-559h400L480-360Z",
	"star": "m233-120 65-281L80-590l288-25 112-265 112 265 288 25-218 189 65 281-247-149-247 149Z",
	"trophy": "M298-120v-60h152v-148q-54-11-96-46.5T296-463q-74-8-125-60t-51-125v-104h164v-88h392v88h164v104q0 73-51 125t-125 60q-16 53-58 88.5T510-328v148h152v60H298Zm-14-406v-166H180v44q0 45 29.5 78.5T284-526Zm392 0q45-10 74.5-43.5T780-648v-44H676v166Z",
	"person": "M480-481q-66 0-108-42t-42-108q0-66 42-108t108-42q66 0 108 42t42 108q0 66-42 108t-108 42ZM160-160v-94q0-38 19-65t49-41q67-30 128.5-45T480-420q62 0 123 15.5T731-360q31 14 50 41t19 65v94H160Z",
	"money": "M40-160v-520h60v460h700v60H40Zm120-120v-520h760v520H160Zm160-60q0-42-29-71t-71-29v100h100Zm440 0h100v-100q-42 0-71 29t-29 71Zm-220-80q50 0 85-35t35-85q0-50-35-85t-85-35q-50 0-85 35t-35 85q0 50 35 85t85 35ZM220-640q42 0 71-29t29-71H220v100Zm640 0v-100H760q0 42 29 71t71 29Z",
	"calendar": "M120-80v-740h125v-60h65v60h340v-60h65v60h125v740H120Zm60-60h600v-430H180v430Z",
	"whistle": "M440-200q-101 0-170.5-69.5T200-440q0-11 1-23t3-21q-5 2-12 3t-12 1q-44 0-72-28t-28-72q0-44 28-72t72-28q31 0 57 18.5t37 46.5q31-28 74.5-46.5T441-680h439v120H680v120q0 101-69.5 170.5T440-200ZM180-540q18 0 29-11t11-29q0-18-11-29t-29-11q-18 0-29 11t-11 29q0 18 11 29t29 11Zm260 180q33 0 56.5-23.5T520-440q0-33-23.5-56.5T440-520q-33 0-56.5 23.5T360-440q0 33 23.5 56.5T440-360Z",
	"settings": "m388-80-20-126q-19-7-40-19t-37-25l-118 54-93-164 108-79q-2-9-2.5-20.5T185-480q0-9 .5-20.5T188-521L80-600l93-164 118 54q16-13 37-25t40-18l20-127h184l20 126q19 7 40.5 18.5T669-710l118-54 93 164-108 77q2 10 2.5 21.5t.5 21.5q0 10-.5 21t-2.5 21l108 78-93 164-118-54q-16 13-36.5 25.5T592-206L572-80H388Zm92-270q54 0 92-38t38-92q0-54-38-92t-92-38q-54 0-92 38t-38 92q0 54 38 92t92 38Z",
	"football": "M425-131q-121 20-194.5 8T146-146q-11-11-23-86.5t8-192.5l294 294Zm70-15L146-495q15-58 44-113t68-94q39-39 95.5-68.5T465-814l349 349q-14 57-43.5 112.5T702-258q-40 40-94.5 69T495-146ZM368-326l266-266-42-42-266 266 42 42Zm461-209L535-829q123-20 195.5-8t83.5 23q11 11 23 85t-8 194Z",
	"energy": "m320-80 40-280H160l360-520h80l-40 320h240L400-80h-80Z",
	"team": "M0-240v-53q0-38.57 41.5-62.78Q83-380 150.38-380q12.16 0 23.39.5t22.23 2.15q-8 17.35-12 35.17-4 17.81-4 37.18v65H0Zm240 0v-65q0-32 17.5-58.5T307-410q32-20 76.5-30t96.5-10q53 0 97.5 10t76.5 30q32 20 49 46.5t17 58.5v65H240Zm540 0v-65q0-19.86-3.5-37.43T765-377.27q11-1.73 22.17-2.23 11.17-.5 22.83-.5 67.5 0 108.75 23.77T960-293v53H780ZM149.57-410q-28.57 0-49.07-20.56Q80-451.13 80-480q0-29 20.56-49.5Q121.13-550 150-550q29 0 49.5 20.5t20.5 49.93q0 28.57-20.5 49.07T149.57-410Zm660 0q-28.57 0-49.07-20.56Q740-451.13 740-480q0-29 20.56-49.5Q781.13-550 810-550q29 0 49.5 20.5t20.5 49.93q0 28.57-20.5 49.07T809.57-410ZM480-480q-50 0-85-35t-35-85q0-51 35-85.5t85-34.5q51 0 85.5 34.5T600-600q0 50-34.5 85T480-480Z",
	"trend": "m123-240-43-43 292-291 167 167 241-241H653v-60h227v227h-59v-123L538-321 371-488 123-240Z",
	"pause": "M555-200v-560h175v560H555Zm-325 0v-560h175v560H230Z",
	"fast": "M104-240v-480l346 240-346 240Zm407 0v-480l346 240-346 240Z",
	"skip": "M680-240v-480h60v480h-60Zm-460 0v-480l346 240-346 240Z",
	"school": "M860-283v-282L479-360 40-600l439-240 441 240v317h-60ZM479-120 189-279v-210l290 159 290-159v210L479-120Z",
	"stadium": "M158-699v-144l144 72-144 72Zm540 0v-144l144 72-144 72Zm-252-36v-144l144 72-144 72ZM370-84q-54-4-106-14t-93-25q-41-15-66-34.5T80-200v-360q0-25 31.5-46.5t85.5-38q54-16.5 127-26t156-9.5q83 0 156 9.5t127 26q54 16.5 85.5 38T880-560v360q0 23-25 42.5T789-123q-41 15-93 25T590-84v-196H370v196Zm110-416q97 0 172.5-14.5T800-558q-23-24-107.5-43T480-620q-128 0-212.5 19T160-558q72 29 147.5 43.5T480-500Z",
	"target": "M480.24-380Q522-380 551-409.24q29-29.23 29-71Q580-522 550.76-551q-29.23-29-71-29Q438-580 409-550.76q-29 29.23-29 71Q380-438 409.24-409q29.23 29 71 29Zm.03 300q-82.74 0-155.5-31.5Q252-143 197.5-197.5t-86-127.34Q80-397.68 80-480.5t31.5-155.66Q143-709 197.5-763t127.34-85.5Q397.68-880 480.5-880t155.66 31.5Q709-817 763-763t85.5 127Q880-563 880-480.27q0 82.74-31.5 155.5Q817-252 763-197.68q-54 54.31-127 86Q563-80 480.27-80Z",
	"flag": "M200-120v-680h343l19 86h238v370H544l-19-85H260v309h-60Z",
	"shield": "M480-81q-140-35-230-162.5T160-523v-238l320-120 320 120v238q0 152-90 279.5T480-81Z",
	"book": "M512-250q50-25 98-37.5T712-300q38 0 78.5 6t69.5 16v-429q-34-17-72-25t-76-8q-54 0-104.5 16.5T512-677v427Zm-30 90q-51-38-111-58.5T248-239q-52 0-112.5 20.5T40-176v-572q42-24 98-38t110-14q63 0 122.5 17T482-731q51-35 109.5-52T712-800q54 0 110 14.5t98 37.5v572q-34-23-95-43t-113-20q-63 0-121 21t-109 58Zm78-414v-48q33-14 67.5-21t72.5-7q26 0 51 4t49 10v44q-24-9-48.5-13.5T700-610q-38 0-73 9.5T560-574Zm0 220v-49q33-14 67.5-20.5T700-430q26 0 51 4t49 10v44q-24-9-48.5-13.5T700-390q-38 0-73 9t-67 27Zm0-110v-48q33-14 67.5-21t72.5-7q26 0 51 4t49 10v44q-24-9-48.5-13.5T700-500q-38 0-73 9.5T560-464Z",
	"work": "M80-120v-600h240v-160h320v160h240v600H80Zm300-600h200v-100H380v100Z",
	"timer": "M360-860v-60h240v60H360Zm90 447h60v-230h-60v230Zm30 332q-74 0-139.5-28.5T226-187q-49-49-77.5-114.5T120-441q0-74 28.5-139.5T226-695q49-49 114.5-77.5T480-801q67 0 125.5 22T710-717l51-51 43 43-51 51q36 40 61.5 97T840-441q0 74-28.5 139.5T734-187q-49 49-114.5 77.5T480-81Z",
	"clipboard": "M120-120v-720h265q5-35 32-57.5t63-22.5q36 0 63 22.5t32 57.5h265v720H120Zm160-160h273v-60H280v60Zm0-170h400v-60H280v60Zm0-170h400v-60H280v60Zm200-177q14 0 24.5-10.5T515-832q0-14-10.5-24.5T480-867q-14 0-24.5 10.5T445-832q0 14 10.5 24.5T480-797Z",
	"heart_hand": "M40-80h154v-394H40v394Zm526 32 314-96v-107H518l-116-40 10-28 116 38h140v-73L349-474h-94v337l311 89Zm80-408L482-616q-30-29-50-64.5T412-758q0-51 35.5-86.5T534-880q34 0 62 17.5t50 43.5q22-26 50-43.5t62-17.5q51 0 86.5 35.5T880-758q0 42-20 77.5T810-616L646-456Z",
	"flame": "M160-400q0-105 50-187t110-138q60-56 110-85.5l50-29.5v132q0 37 25 58.5t56 21.5q17 0 32.5-7t28.5-23l18-22q72 42 116 116.5T800-400q0 95-49 171.5T622-113q23-26 35.5-58t12.5-67q0-38-14-71.5T615-370L480-502 346-370q-28 27-42 60.5T290-238q0 35 12.5 67t35.5 58q-80-39-129-115.5T160-400Zm320-18 92 90q18 18 28 41t10 49q0 53-38 90.5T480-110q-54 0-92-37.5T350-238q0-26 9.5-49t28.5-41l92-90Z",
	"film": "M80-160v-640h60l74 152h130l-74-152h89l74 152h130l-74-152h89l74 152h130l-74-152h172v640H80Z",
	"mood": "M626-533q22.5 0 38.25-15.75T680-587q0-22.5-15.75-38.25T626-641q-22.5 0-38.25 15.75T572-587q0 22.5 15.75 38.25T626-533Zm-292 0q22.5 0 38.25-15.75T388-587q0-22.5-15.75-38.25T334-641q-22.5 0-38.25 15.75T280-587q0 22.5 15.75 38.25T334-533Zm146 272q66 0 121.5-35.5T682-393H278q26 61 81 96.5T480-261Zm0 181q-83 0-156-31.5T197-197q-54-54-85.5-127T80-480q0-83 31.5-156T197-763q54-54 127-85.5T480-880q83 0 156 31.5T763-763q54 54 85.5 127T880-480q0 83-31.5 156T763-197q-54 54-127 85.5T480-80Z",
	"handshake": "m484-104 445-447-338-338-89 89 235 235-107 106-185-185-252 250 57 57 213-213 22 21-213 213 56 56 213-212 21 21-214 213 57 57 214-214 21 21-213 213 57 57ZM169-412l275-275 186 186 64-64-325-325L30-551l139 139Z",
	"heart": "m480-121-41-37q-106-97-175-167.5t-110-126Q113-507 96.5-552T80-643q0-90 60.5-150.5T290-854q57 0 105.5 27t84.5 78q42-54 89-79.5T670-854q89 0 149.5 60.5T880-643q0 46-16.5 91T806-451.5q-41 55.5-110 126T521-158l-41 37Z",
	"brain": "M449-374h60l3-44q12-2 22.5-8.5T553-441l42 14 28-48-30-24q5-14 5-29t-5-29l30-24-28-48-42 14q-8-8-19-14t-22-9l-3-44h-60l-3 44q-11 3-22 9t-19 14l-42-14-28 48 30 24q-5 14-5 29t5 29l-30 24 28 48 42-14q8 8 18.5 14.5T446-418l3 44Zm30-84q-29 0-49.5-20.5T409-528q0-29 20.5-49.5T479-598q29 0 49.5 20.5T549-528q0 29-20.5 49.5T479-458ZM240-80v-172q-57-52-88.5-121.5T120-520q0-150 105-255t255-105q125 0 221.5 73.5T827-615l64 255H760v200H600v80H240Z",
	"medal": "m370-80 42-134-109-81h135l25-97-183-107v-381h400v381L496-392l26 97h134l-109 81 42 134-109-81-110 81Zm114-374 30-16v-350h-60v350l30 16Z",
	"mic": "M480-423q-43 0-72-30.92-29-30.91-29-75.08v-251q0-41.67 29.44-70.83Q437.88-880 479.94-880t71.56 29.17Q581-821.67 581-780v251q0 44.17-29 75.08Q523-423 480-423Zm-30 303v-136q-106-11-178-89t-72-184h60q0 91 64.29 153t155.5 62q91.21 0 155.71-62Q700-438 700-529h60q0 106-72 184t-178 89v136h-60Z",
	"pencil": "M121-120v-128l616-616 128 128-616 616H121Zm618-577 40-40-41-41-40 40 41 41Z",
	"strength": "m550-84-42-42 142-142-382-382-142 142-42-42 56-58-56-56 85-85-42-42 42-42 43 41 84-84 56 56 58-56 42 42-142 142 382 382 142-142 42 42-56 58 56 56-86 86 42 42-42 42-42-42-84 84-56-56-58 56Z",
	"rocket": "m98-537 168-168q14-14 33-20t39-2l77 14q-55 62-89 117.5T263-466L98-537Zm202 89q27-73 68-137.5T461-702q88-88 201-131.5T873-860q17 98-26 211T716-448q-52 52-117 93t-138 68L300-448Zm286-125q20 20 49.5 20t49.5-20q20-20 20-49.5T685-672q-20-20-49.5-20T586-672q-20 20-20 49.5t20 49.5ZM551-85l-72-165q74-29 129.5-63T726-402l14 77q4 20-2 39.5T718-252L551-85ZM162-318q35-35 85-35.5t85 34.5q35 35 35 85t-35 85q-26 26-81 43T87-74q15-109 32-163.5t43-80.5Z",
	"repeat": "M280-80 120-240l160-160 42 44-86 86h464v-160h60v220H236l86 86-42 44Zm-80-450v-220h524l-86-86 42-44 160 160-160 160-42-44 86-86H260v160h-60Z",
	"range": "M80-240v-480h190v240h60v-240h120v240h60v-240h120v240h60v-240h190v480H80Z",
	"stats": "M660-160v-280h140v280H660Zm-250 0v-640h140v640H410Zm-250 0v-440h140v440H160Z",
	"upgrade": "M280-160v-60h400v60H280Zm170-170v-356L329-565l-42-42 193-193 193 193-42 42-121-121v356h-60Z",
	"trash": "M367-266h60v-399h-60v399Zm166 0h60v-399h-60v399ZM201-120v-630h-41v-60h188v-30h264v30h188v60h-41v630H201Z",
	"wind": "M465-160q-54 0-85.5-28T348-273h68q0 26 11.5 39.5T465-220q27 0 38.5-12t11.5-41q0-29-11.5-42.5T465-329H80v-60h385q54 0 82 28t28 88q0 57-28 85t-82 28ZM80-568v-60h548q37 0 54-17.5t17-58.5q0-41-17-58.5T628-780q-38 0-55 20.5T556-708h-60q0-58 35-95t97-37q61 0 96 35.5T759-704q0 65-35 100.5T628-568H80Zm672 330v-60q35 0 51.5-19.5T820-374q0-38-18.5-55T748-446H80v-60h668q62 0 97 35t35 97q0 64-33 100t-95 36Z",
	# Weather (drawn for the game, in the same grid and filled style).
	"sun": "M480-650a170 170 0 1 0 0 340a170 170 0 1 0 0-340ZM740 -510L880 -510L880 -450L740 -450ZM685 -317L784 -218L742 -176L643 -275ZM510 -220L510 -80L450 -80L450 -220ZM317 -275L218 -176L176 -218L275 -317ZM220 -450L80 -450L80 -510L220 -510ZM275 -643L176 -742L218 -784L317 -685ZM450 -740L450 -880L510 -880L510 -740ZM643 -685L742 -784L784 -742L685 -643Z",
	"moon": "M560-860A380 380 0 1 0 860-300A330 330 0 0 1 560-860Z",
	"rain": "M260-400q-75 0-127.5-50.5T80-570q0-66 44-115t111-56q22-71 85-115t140-44q96 0 166.5 63T709-680q71 5 121 54.5T880-510q0 46-32 78t-78 32H260ZM300 -340L350 -340L290 -120L240 -120ZM470 -340L520 -340L460 -120L410 -120ZM640 -340L690 -340L630 -120L580 -120Z",
	"snow": "M510 -860L510 -100L450 -100L450 -860ZM166 -696L824 -316L794 -264L136 -644ZM824 -644L166 -264L136 -316L794 -696ZM808 -282L663 -243L650 -292L795 -331ZM777 -439L815 -295L767 -282L728 -427ZM473 -97L367 -203L402 -238L508 -132ZM593 -203L487 -97L452 -132L558 -238ZM145 -295L183 -439L232 -427L193 -282ZM297 -243L152 -282L165 -331L310 -292ZM152 -678L297 -717L310 -668L165 -629ZM183 -521L145 -665L193 -678L232 -533ZM487 -863L593 -757L558 -722L452 -828ZM367 -757L473 -863L508 -828L402 -722ZM815 -665L777 -521L728 -533L767 -678ZM663 -717L808 -678L795 -629L650 -668Z",
	"cup": "M298-120v-60h152v-148q-54-11-96-46.5T296-463q-74-8-125-60t-51-125v-104h164v-88h392v88h164v104q0 73-51 125t-125 60q-16 53-58 88.5T510-328v148h152v60H298Zm-14-406v-166H180v44q0 45 29.5 78.5T284-526Zm392 0q45-10 74.5-43.5T780-648v-44H676v166Z",
}

## Full-color picture icons: drawn as they are (the color is ignored), scaled
## to `px`. The Glory Cash coin and the Glory Points emblem mark their
## currencies everywhere they're shown.
const RASTER := {"glory_cash": "res://assets/ui/glory_cash.png", "glory_points": "res://assets/ui/glory_points.png"}

static var _cache := {}

## The currency's coin (a RASTER icon).
const GLORY_CASH := "glory_cash"
## The Glory Points emblem (a RASTER icon).
const GLORY_POINTS := "glory_points"
static var _gc_re: RegEx = null
static var _gp_re: RegEx = null


## True when `text` names the currency: "Glory Cash" (any case) or the unit "GC".
## Widgets use it to put the coin beside every mention (coin_or, coin_label).
static func mentions_glory_cash(text: String) -> bool:
	if _gc_re == null:
		_gc_re = RegEx.create_from_string("(?i:glory cash)|\\bGC\\b")
	return _gc_re.search(text) != null


## True when `text` names Glory Points: "Glory Point(s)" (any case) or the unit "GP".
static func mentions_glory_points(text: String) -> bool:
	if _gp_re == null:
		_gp_re = RegEx.create_from_string("(?i:glory points?)|\\bGP\\b")
	return _gp_re.search(text) != null


## The currency icon `text` names (the Glory Cash coin first, then the Glory
## Points emblem), or "" for neither.
static func currency_icon(text: String) -> String:
	if mentions_glory_cash(text):
		return GLORY_CASH
	return GLORY_POINTS if mentions_glory_points(text) else ""


## The currency's icon name when `text` names one, else `icon`.
static func coin_or(text: String, icon: String) -> String:
	var cur := currency_icon(text)
	return cur if cur != "" else icon


## Puts a small coin in front of a label's text when it names the currency.
## The label stays a Label: its text moves right by the coin's width (a left
## margin) and the coin sits on the first line, so wrapping text keeps its
## shape. Left-aligned labels only. Returns `l`.
static func coin_label(l: Label) -> Label:
	var cur := currency_icon(l.text)
	if cur == "" or l.horizontal_alignment != HORIZONTAL_ALIGNMENT_LEFT \
			or l.has_meta("gc_coin"):
		return l
	l.set_meta("gc_coin", true)
	var coin := TextureRect.new()
	coin.name = "GloryCashCoin"
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(coin)
	var place := func() -> void:
		var line := float(l.get_line_height())
		var px := roundi(clampf(line * 0.8, 16.0, 64.0))
		coin.texture = texture(cur, Brand.WHITE, px)
		coin.size = Vector2(px, px)
		var box: StyleBox = l.get_theme_stylebox("normal")
		var top := box.content_margin_top if box != null and box.content_margin_top > 0.0 else 0.0
		coin.position = Vector2(0.0, top + (line - px) / 2.0)
		var pad := (box.duplicate() as StyleBox) if box != null else StyleBoxEmpty.new()
		pad.content_margin_left = px + roundf(px * 0.35)
		l.add_theme_stylebox_override("normal", pad)
	l.ready.connect(place, CONNECT_ONE_SHOT)
	return l


## The icon `name` drawn at `px` pixels in `color` (cached). A RASTER icon
## keeps its own colors.
static func texture(name: String, color: Color, px: int = 40) -> Texture2D:
	if RASTER.has(name):
		return _raster(name, px)
	var key := "%s|%s|%d" % [name, color.to_html(), px]
	if _cache.has(key):
		return _cache[key]
	var d: String = PATHS.get(name, PATHS["info"])
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s">' % [px, px, VIEWBOX] \
		+ '<path fill="#%s" fill-opacity="%.3f" d="%s"/></svg>' % [color.to_html(false), color.a, d]
	var img := Image.new()
	if img.load_svg_from_string(svg, 1.0) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## A TextureRect for `name` (mouse-transparent, fixed size).
static func rect(name: String, color: Color, px: int = 40) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture(name, color, px)
	r.custom_minimum_size = Vector2(px, px)
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func names() -> Array:
	return PATHS.keys() + RASTER.keys()


static func has(name: String) -> bool:
	return PATHS.has(name) or RASTER.has(name)


static func _raster(name: String, px: int) -> Texture2D:
	var key := "%s|raster|%d" % [name, px]
	if _cache.has(key):
		return _cache[key]
	var src: Texture2D = load(RASTER[name])
	if src == null:
		return texture("info", Brand.WHITE, px)
	var img := src.get_image()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
