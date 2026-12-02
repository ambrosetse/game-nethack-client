-- NetHack quest.lua	$NHDT-Date: 1726894904 2024/09/21 05:01:44 $  $NHDT-Branch: NetHack-3.7 $:$NHDT-Revision: 1.10 $
-- Copyright (c) 2021 by Pasi Kallinen
-- NetHack may be freely redistributed.  See license for details.
-- TODO:
--  - output = "verbalize"
--  - export the quest string replacements to lua, instead of %H etc
--  - allow checking if hero is carrying item (see comments for %Cp Arc 00042)
--  - fold quest_portal, quest_portal_again, quest_portal_demand into one
--  - write tests to check questtext validity?
--  - qt_pager hack(?): if (qt_msg->delivery == 'p' && strcmp(windowprocs.name, "X11"))




-- text = "something"
-- Text is shown to the user.

-- synopsis = "something"
-- Synopsis is inserted into the message history.
--
-- output = "pline" | "menu" | "text"
-- The output can be manually set by using output = "menu"
-- Valid values for output are "pline", "text", and "menu, defaulting to
-- pline, unless the text contains newlines, or is too long to fit a message buffer,
-- then will be shown as a text window instead.



questtext = {
   -- If a role doesn't have a specific message, try a fallback
   msg_fallbacks = {
      goal_alt = "goal_next"
   },
   common = {
      TEST_PATTERN = {
         output = "text",
         text = [[%p:	return(plname);
 %c:	return(pl_character);
 %r:	return((char *)rank_of(u.ulevel));
 %R:	return((char *)rank_of(MIN_QUEST_LEVEL));
 %s:	return((flags.female) ? "sister" : "brother" );
 %S:	return((flags.female) ? "daughter" : "son" );
 %l:	return((char *)ldrname());
 %i:	return(intermed());
 %o:	return(artiname());
 %O:	return(shortened(artiname()));
 %n:	return((char *)neminame());
 %g:	return((char *)guardname());
 %G:	return((char *)align_gtitle(u.ualignbase[1]));
 %H:	return((char *)homebase());
 %a:	return(Alignnam(u.ualignbase[1]));
 %A:	return(Alignnam(u.ualign.type));
 %d:	return((char *)align_gname(u.ualignbase[1]));
 %D:	return((char *)align_gname(A_LAWFUL));
 %C:	return("chaotic");
 %N:	return("neutral");
 %L:	return("lawful");
 %x:	return((Blind) ? "sense" : "see");
 %Z:	return("The Dungeons of Doom");
 %%:	return(percent_sign);
 a suffix:	return an(root);
 A suffix:	return An(root);
 C suffix:	return capitalized(root);
 h suffix:	return pronoun(he_or_she, mon_of(root)); /* for %l,%n,%d,%o */
 H suffix:	return capitalized(pronoun(he_or_she, mon_of(root)));
 i suffix:	return pronoun(him_or_her, mon_of(root));
 I suffix:	return capitalized(pronoun(him_or_her, mon_of(root)));
 j suffix:	return pronoun(his_or_her, mon_of(root));
 J suffix:	return capitalized(pronoun(his_or_her, mon_of(root)));
 p suffix:	return makeplural(root);
 P suffix:	return makeplural(capitalized(root));
 s suffix:	return s_suffix(root);
 S suffix:	return s_suffix(capitalized(root));
 t suffix:	return strip_the_prefix(root);]],
      },
      angel_cuss = {
         "「悔改吧，汝便可得救！」",
         "「汝將為汝的傲慢付出代價！」",
         "「很快，我的孩子，汝就要去見汝的造物主了。」",
         "「偉大的%D派我來讓你為你的罪孽付出代價！」",
         "「%D的憤怒如今降臨於你！」",
         "「汝的性命如今歸%D所有！」",
         "「汝想領受最後的祝福嗎？」",
         "「汝不過是一片無神的虛空。」",
         "「汝不配尋求護身符。」",
         "「沒有人料得到西班牙宗教裁判所！」",
         "「審判已降於汝身，%p。」",
         "「汝的清算之日已近，%p。」",
         "「汝將被帶到%D面前，為汝的罪行受審！」",
         "「以%D為證，我將把汝擊倒。」",
      },
      banished = {
         synopsis = "[你背叛了對%d的忠誠，被逐出%H。]",
         output = "text",
         text = [[「你背叛了所有效忠於%d的人，而你自己也曾是其中之一。我對%d的忠誠堅
定不移，我無法寬恕，也無法接受你的所作所為。

離開這裡。你永遠不得再踏入%H一步。你所追尋之物已永遠失落，因為沒有
開啟之鈴，你將永遠無法進入那持有護身符者所居之處。

走吧！你已被逐出此地。]],
      },
      demon_cuss = {
         "「我一看汝那顆石頭腦袋，還誤以為汝是一座雕像呢。」",
         "「常來這裡嗎？」",
         "「痛楚會讓汝興奮嗎？要不要改用鞭子？」",
         "「我把汝的肺扯出來時，汝以為會覺得癢嗎？」",
         "「吃黏液去死吧！」",
         "「去吧，去找汝的媽媽來！我等著。」",
         "「去跟一群獨角獸玩跳山羊吧！」",
         "「汝是喝醉了，還是向來都這麼笨手笨腳？」",
         "「這次就打汝一頓屁股放過汝，下不為例。」",
         "「我見過比汝更聰明（也更好看）的酸液團。」",
         "「看！汝的鞋帶鬆了！」",
         "「饒了我吧！汝想讓我笑死嗎？」",
         "「快逃啊！活下來改天再逃！」",
         "「汝打架最好比汝穿衣服強一點！」",
         "「汝和汝的表親之間，美杜莎還比較漂亮。」",
         "「我看汝剛才對那邊那具屍體動了不自然的心思吧，嗯，無賴？」",
         "「拿根橡皮管塞進汝的鼻孔吧！」",
         "「說真的，汝的屍體也不會比現在更臭了！」",
         "「等等！我變成網格蟲，給汝一點勝算！」",
         "「何必找護身符？汝只會把它弄丟，蠢貨。」",
         "「汝應該去當喜劇演員，汝的本事實在太可笑了！」",
         "「汝的眼神如此空洞，我還以為汝是浮眼！」",
         "「汝的腦袋連奪心魔都不屑一啃！」",
         "「只有汝的倒影才會愛汝！」",
         "「汝有沒有想過遮一遮汝的體臭？」",
         "「且慢！汝這張臉真是最精緻的酷刑！」",
         "「我本想朝汝放個屁，但那恐怕反而會改善汝的氣味！」",
      },
      legacy = {
         synopsis = "[%dC選中了你，要你為%dI奪回彥多護身符。]",
         output = "menu",
         text = [[%d之書上如此記載：

    創世之後，殘暴之神摩洛反抗造物主馬爾杜克的權威。
    摩洛從馬爾杜克手中盜走了眾神神器中最強大的一件
    ──彥多護身符，並將它藏在冥界葛汗諾姆的幽暗洞穴中；
    如今他潛伏於彼，等待時機。

你的%G%d想要得到護身符，藉此在眾神之中取得應有的至高地位。

你，一名剛受完訓練的%r，自出生起便被預言為%d的工具。你注定要為你的
神祇奪回護身符，或在嘗試中死去。你的命運之時已經到來。為了我們所有
人：勇敢地與%d同行吧！]],
      },
-- starting with 'pauper' option set, last paragraph differs from normal legacy
      pauper_legacy = {
         synopsis = "[%dC選中了你，要你為%dI奪回彥多護身符。]",
         output = "menu",
         text = [[%d之書上如此記載：

    創世之後，殘暴之神摩洛反抗造物主馬爾杜克的權威。
    摩洛從馬爾杜克手中盜走了眾神神器中最強大的一件
    ──彥多護身符，並將它藏在冥界葛汗諾姆的幽暗洞穴中；
    如今他潛伏於彼，等待時機。

你的%G%d想要得到護身符，藉此在眾神之中取得應有的至高地位。

你，一名未受訓練的%r，一直未能做好成為%d之工具的充分準備。儘管如此，
你仍注定要為你的神祇奪回護身符，或在嘗試中死去。你的命運之時已經到
來。為了我們所有人：勇敢地與%d同行吧！]],
      },
      quest_complete_no_bell = {
         text = [[「被%n囤藏的那只銀鈴，對於找到彥多護身符將不可或缺。」]],
      },
      quest_portal = {
         output = "pline",
         text = [[你收到一則來自%l的微弱心靈感應訊息：
%H急需你的幫助！
去找一個……的傳送裝置。
你沒能聽清最後那段訊息。]],
      },
      quest_portal_again = {
         text = "你再次感覺到%l在懇求幫助。",
      },
      quest_portal_demand = {
         text = "你再次感覺到%l在要求你前往。",
      },
   },
   Arc = {
      assignquest = {
         synopsis = "[%nC偷走了%o。找到%i，打倒%ni，並帶回%O。]",
         output = "text",
         text = [[「學院正逢危難之時，因為%na偷走了%o。沒有了它，大學董事會很快就不
得不撤銷我們的研究經費。

「你必須找到%i的入口。你會在裡面找到%n。

「然後你必須打倒%n，把%o帶回來給我。

「唯有如此，我們才能阻止可能讓這所學院關門的預算刪減。

「願%d的智慧指引你。」]],
      },
      badalign = {
         synopsis = "[「%pC，你已偏離了%a之道。淨化你自己吧！」]",
         output = "text",
         text = [[「%pC！我聽說你一直在用馬虎的手法。你最近的成果實在稱不上是%ra該有
的水準！

「你怎麼會偏離%a之道呢？離開這裡，等你淨化了自己再回來。」]],
      },
      badlevel = {
         synopsis = "[%pC，區區一個%r經驗太淺了。]",
         output = "text",
         text = [[「%p，你的經驗還太淺，無法承擔如此艱鉅的任務。區區一個%r不可能經受
得住所需的嚴酷考驗而活下來。去吧，等你的冒險讓你學到更多之後再來。」]],
      },
      discourage = {
         "「儘管放手一搏吧，%p。你打不倒我的。」",
         "「我要趁你還有氣息時，把你的血肉從身上撕下來！」",
         "「先是你，%p，然後我要毀掉你的導師%l。」",
         "「累了嗎，%p？我的力量來自我的主人，絕不會衰竭！」",
         "「我要把汝的靈魂從汝的軀體中扯出來吞噬掉！」",
         "「你太過%a了──這使你軟弱。你將死在這裡。」",
         "「%d已經拋棄你了！你完了！」",
         "「區區一個%r休想打倒我！」",
         "「如果你就是%l能派來的最強者，那我沒什麼好怕的。」",
         "「去死吧，%c！我要把你的屍骸當作戰利品展示。」",
      },
      encourage = {
         "「小心，%n既強大又狡猾。」",
         "「要找到%i的入口，你必須通過許多陷阱。」",
         "「%nt也許經不起魔法寒冷的攻擊。」",
         "「當你遇上%n時，向%d祈求吧。」",
         "「你必須消滅%n。否則它會一直追殺你。」",
         "「%oC是強大的護符。有了它，你就能消滅%n。」",
         "「帶著%d的祝福出發吧。」",
         "「我會讓我的%gP留意你的歸來。」",
         "「記住，不要偏離真正的%a之道。」",
         "「當你接近時，或許能感應到%o。」",
      },
      firsttime = {
         synopsis = "[你抵達了%H，但情況不太對勁。]",
         output = "text",
         text = [[你突然置身於熟悉的環境中。遠處的建築似乎是你的母校，但有些不對勁。
感覺就像最近發生過暴動，或是%H遭到了圍攻。

所有的窗戶都被木板封住，入口周圍散落著各種物品。

遠處似乎有奇怪而令人生畏的身影在移動。]],
      },
      goal_alt = {
         text = "你回到了%ns巢穴。",
      },
      goal_first = {
         synopsis = "[這種奇怪的感覺必定是%o的存在。]",
         output = "text",
         text = [[一股奇怪的感覺湧上心頭，你回想起在%l的多場講課中學到的種種。

你意識到，這種感覺必定是%o的存在。]],
      },
      goal_next = {
         text = "%o那熟悉的存在感瀰漫在空氣中。",
      },
      gotit = {
         synopsis = "[%o的力量流遍你的全身！你必須把它交還給%l。]",
         output = "text",
         text = [[%o的力量流遍你的全身！你覺得自己現在就算對上彥多巫師本人也能獲勝，
但你知道你必須把%o交還給%l。]],
      },
      guardtalk_after = {
         "「前幾天晚上你有看拉許．拉魯演的《老懷俄明之歌》嗎？」",
         "「嘿，老兄，有幻覺藥水要賣嗎？」",
         "「我看你這下肯定能升上正教授了。」",
         "「所以，%n和你的入學考試，哪個比較慘？」",
         "「%oC是很了不起，但比不上我挖出來的那些骨頭！」",
      },
      guardtalk_before = {
         "「前幾天晚上你有看拉許．拉魯演的《老懷俄明之歌》嗎？」",
         "「嘿，老兄，有幻覺藥水要賣嗎？」",
         "「你有看到%l上次發掘帶回來的那件古物嗎？」",
         "「那*你*覺得我們是從哪個物種演化來的？」",
         "「原來你就是%ls得意門生！真不知道他看上你哪一點。」",
      },
      hasamulet = {
         synopsis = "[把護身符帶到星界，在%d的祭壇上獻上它。]",
         output = "text",
         text = [[「恭喜你，%p。我還在想是否有人能勝過那巫師和摩洛的爪牙。現在，你必
須踏上最後一次冒險。

「帶上護身符，設法前往星界。你必須在那裡找到%d的祭壇，並在祭壇上獻
上護身符，以完成你的使命。

「記住，你現在的路應該始終向上。」]],
      },
      killed_nemesis = {
         text = "%n的軀體在一團有毒的煙霧中消散了。",
      },
      leader_first = {
         synopsis = "[「你回來了，%p，來面對一項艱難的任務。」]",
         output = "text",
         text = [[「你終於回來了，%p。你一直是我最有前途的學生。讓我看看你是否已準備
好迎接你職業生涯中最艱難的任務。」]],
      },
      leader_last = {
         synopsis = "[「%pC，你辜負了我們。滾吧！」]",
         output = "text",
         text = [[「%p，你辜負了我們。我所有細心的栽培都白費了。滾吧！你在這所學院的
終身職已被撤銷！

「你是這個行業的恥辱！」]],
      },
      leader_next = {
         text = [[「%p，你又站在我面前了。
讓我看看你這段期間是否累積了經驗。」]],
      },
      leader_other = {
         text = [[「%p，你又一次從野外回來了。
你終於準備好去完成那項必須完成的任務了嗎？」]],
      },
      locate_first = {
         synopsis = "[這座陰森的建築裡必定藏著%i的入口。]",
         output = "text",
         text = [[一片平原在你面前展開。平原的另一頭矗立著一座陰森的建築。

你有種感覺，你很快就會找到%i的入口。]],
      },
      locate_next = {
         text = "你又一次來到%i的入口附近。",
      },
      nemesis_first = {
         synopsis = "[「來吧，%p，我要毀滅你！」]",
         output = "text",
         text = [[「所以，%p，你以為你能成功奪回%o，就在你的老師%l已經失敗之後？

「來吧，盡你所能！我會毀滅你，再啃你的骨頭。」]],
      },
      nemesis_next = {
         synopsis = "[「你又想勝過我了嗎，%p？你永遠奪不回%o。」]",
         output = "text",
         text = [[「你又想勝過我了，是嗎，%p？好吧，你會再失敗一次。

「你永遠奪不回%o。

「我要把你的靈魂帶到本源界，供我的主人取樂。」]],
      },
      nemesis_other = {
         text = "「你還不死心，%p！很好。現在，你就去死吧！」",
      },
      nemesis_wantsit = {
         text = [[「我要從你手中奪走%o，%p，然後再大啖你的內臟！」]],
      },
      nexttime = {
         text = "你又一次回到了%H。",
      },
      offeredit = {
         synopsis = "[%lC吩咐你從今以後守護%o。]",
         output = "text",
         text = [[%lC輕觸了%o一下，凝視著它，然後對你微笑道：

「做得好，%p。你打倒了%n，奪回了%o。但我擔心它在這裡永遠不會安全。

請帶著%o一起走吧。你，%p，現在比我更能守護它。

願%d的祝福伴隨你、守護你。」]],
      },
      offeredit2 = {
         synopsis = "[「穿過魔法傳送門，前往%Z，繼續尋找護身符吧。」]",
         output = "text",
         text = [[「小心，%p！%oC可能會碎掉，那將是悲慘的損失。你現在是它的守護者了，
是時候繼續尋找護身符了。%Z正等著你穿過帶你來此的魔法傳送門歸去。」]],
      },
      othertime = {
         text = [[你回到了%H。
你有種奇怪的感覺，這也許是你最後一次來這裡了。]],
      },
      posthanks = {
         synopsis = "[「你為%d奪回彥多護身符的任務有進展了嗎？」]",
         output = "text",
         text = [[「歡迎回來，%p。你為%d奪回彥多護身符的任務有進展了嗎？」]],
      },
   },
   Bar = {
      assignquest = {
         synopsis = "[「找到%n，打倒%ni，把%o帶回來給我們。」]",
         output = "text",
         text = [[「世界極需你的幫助，%p。

「大約六個月前，我得知一名人稱%n的神祕術士，開始在%ni身邊聚集一大
群亡命之徒與強盜。

「差不多同一時間，你曾與之並肩馳騁的這些人，從一支圖蘭商隊手中『解
放』了一件強大的魔法護符──%o。

「%nC和%nj黑色大軍席捲了%i，擊敗了那裡的人，把他們趕進了沙漠。他奪
走了%o，企圖讓它屈從於%nj意志。我察覺到命運之流的微妙變化，便加入
了這些人。然後我發出了召喚你的訊息。

「如果%n能讓%o屈從於%nj意志，他將變得幾乎無法被摧毀。屆時他便能奴
役全世界人們的心智。你是唯一的希望。眾神眷顧著你，有%d在你身後，唯
有你能打倒%n。

「你必須前往%i。從那裡，你可以追蹤到%n，打倒%ni，把%o帶回來給我們。
唯有如此，世界才能安全。」]],
      },
      badalign = {
         synopsis = "[「你已偏離了%a之道。等你贖罪之後再回來。」]",
         output = "text",
         text = [[「%pC！你已偏離了%a之道！如果你在這種狀態下試圖戰勝%n，他必定會奴
役你的靈魂。你唯一的希望，也是我們唯一的希望，就在於你的淨化。去吧，
等你覺得準備好了再回來。」]],
      },
      badlevel = {
         synopsis = "[「你的經驗太淺。等你成為%Ra之後再回來。」]",
         output = "text",
         text = [[「%p，恐怕你的經驗還太淺，無法面對%n。唯有在%d幫助下的%Ra，才有望
打倒%ni。」]],
      },
      discourage = {
         "「今晚我的寵物們會拿你的屍骸當晚餐！」",
         "「你這種%ra真是丟人現眼。」",
         "「趁還來得及快逃吧，%c。我的下一道咒語就是你的最後一刻。」",
         "「我要用你的皮來裝訂我的下一本魔法書。」",
         "「%d現在保護不了你了。你就死在這裡吧。」",
         "「你那%a的本性使你軟弱。你打不倒我的。」",
         "「來吧，%c。我殺了你之後，就讓大軍去對付你的部落。」",
         "「等你一死，我的大軍就會收拾掉%l和你的部落。」",
         "「戰鬥吧，%c，還是你害怕強大的%n？」",
         "「你失敗了，%c。現在，我的勝利已然完成。」",
      },
      encourage = {
         "「%nC精通黑暗之術，但並非刀槍不入。」",
         "「記住，%n是一名偉大的術士。他生活在亞特蘭提斯的時代。」",
         "「如果你失敗了，%p，我將無法長久保護這些人。」",
         "「要進入%i，你必須非常隱密。大軍會嚴加戒備。」",
         "「在你需要的時候，向%d祈求吧。」",
         "「願%d保護你，指引你的腳步。」",
         "「如果你能拿到%o，就帶在身上祈求好運吧。」",
         "「我無法抵擋%ns巫術。但%d會幫助你。」",
         "「別怕%n。我知道你能打倒%ni。」",
         "「你前方還有一條偉大的道路要走，%p，但得先打倒%n才行。」",
      },
      firsttime = {
         synopsis = "[你來到%H附近，但感覺到附近有邪惡的魔法。]",
         output = "text",
         text = [[你謹慎地審視四周，全身感官都警覺著任何可能的危險跡象。在遠處，你可
以%x%H那熟悉的輪廓。

但你心想，%l為什麼會在那裡呢？

突然，你感覺到空氣中瀰漫著邪惡魔法的氣息，頸後的汗毛全都豎了起來。

你不假思索地備好武器，低聲咕噥道：

    「以%d之名，今天必將血流成河。」]],
      },
      goal_first = {
         synopsis = "[這裡必定就是%n的巢穴。]",
         output = "text",
         text = [[你感覺到周圍的空氣中充斥著一股能量，頸後的汗毛豎了起來。你壓下想讓
你轉身逃跑的原始恐慌。這裡必定就是%n的巢穴。]],
      },
      goal_next = {
         text = "你再次感覺到周圍的空氣中瀰漫著沉重而惡毒的魔法能量。",
      },
      gotit = {
         synopsis = "[你感覺到%o的力量流過你的雙手。]",
         output = "text",
         text = [[當你拿起%o時，你感覺到它的力量流過你的雙手。即使你正握著它，它似乎
同時存在於兩個以上的地方。]],
      },
      guardtalk_after = {
         "「這裡的仗打得真痛快──敵人的血浸透了土地！」",
         "「記住，榮耀就是把敵人踩在腳下！」",
         "「大軍已被擊潰，好日子又要回來了。」",
         "「你打倒了%n，為我們的氏族帶來了莫大的榮耀。」",
         "「你將會是%l的合格繼承人。」",
      },
      guardtalk_before = {
         "「這裡的仗打得真痛快──敵人的血浸透了土地！」",
         "「記住，榮耀就是把敵人踩在腳下！」",
         "「自從大軍來了以後，就沒什麼財寶可搶了。」",
         "「大軍人多勢眾，但沒什麼膽量。」",
         "「%lC是個怪人，但他幫忙保護了我們。」",
      },
      hasamulet = {
         synopsis = "[「把護身符帶到星界%d的祭壇上獻上它。」]",
         output = "text",
         text = [[「這真是太奇妙了，%p。我原本擔心你不可能完成你的任務，但你竟然擁有
了彥多護身符！

「自你離開後，我一直不斷研讀賢者們的典籍。在《斯凱洛斯之書》中，我
找到了這段話：

    %d將使一名孩子降生於世。這孩子將經由戰鬥與魔法的試煉
    而變得強大，因為這是%d的旨意。據說%d之子將奪回
    在太初之時從造物主那裡被盜走的彥多護身符。

「既然你現在擁有了護身符，%p，我猜那本書說的就是你。

    %d之子將帶著護身符前往星界，那裡有%d的大神殿。
    護身符將在那裡%dJ祭壇上獻給%d。屆時這孩子將永遠
    以所有%cP的勇士身分侍立於%d身旁。

「我所知道的就這些了，%p。希望對你有幫助。」]],
      },
      killed_nemesis = {
         synopsis = "[%nC詛咒了你，但你感覺到那股壓倒性的魔法氣息正在消退。]",
         output = "text",
         text = [[%nC倒在地上，對你發出最後的詛咒。接著%nj軀體慢慢淡去，彷彿消散在你
周圍的空氣中。你漸漸意識到，空氣中那股壓倒性的魔法氣息已開始消退。]],
      },
      leader_first = {
         synopsis = "[「你終於回來了。有一項偉大的任務等著你去承擔。」]",
         output = "text",
         text = [[「啊，%p。你終於回來了。世界正迫切需要你的幫助。有一項偉大的任務等
著你去承擔。

「但首先，我必須看看你是否已準備好迎接這樣的挑戰。」]],
      },
      leader_last = {
         synopsis = "[「你背叛了%d；%n很快就會毀滅我們。滾吧！」]",
         output = "text",
         text = [[「呸！你背叛了眾神，%p。你永遠得不到你所渴望的榮耀。你未能遵循真正
的道路，已經斷送了這樣的未來。

「我會盡我所能保護這些人，但%n很快就會擊敗我，並毀滅所有曾稱你為%s
的人。現在，滾吧！」]],
      },
      leader_next = {
         text = "「%p，你回來了。現在準備好接受挑戰了嗎？」",
      },
      leader_other = {
         text = "「你又站在我面前了，%p。想必你已做好準備。」",
      },
      locate_first = {
         synopsis = "[你找到了%i。]",
         output = "text",
         text = [[沙漠的微風中飄來了水的氣息。你知道你已經找到了%i。]],
      },
      locate_next = {
         text = "你又一次有機會潛入%i。",
      },
      nemesis_first = {
         synopsis = "[%nC誇耀%nh殺過許多人。「準備受死吧，%c。」]",
         output = "text",
         text = [[「所以，這就是那個二流術士%l派來替%lj辦事的傢伙。在你之前我已殺過
許多人。你可沒法讓我玩得盡興。

「準備受死吧，%c。」]],
      },
      nemesis_next = {
         text = "「我已在你身上浪費太多時間了。現在，你就去死吧。」",
      },
      nemesis_other = {
         text = "「你又回來了，%c！現在準備好赴死了嗎？」",
      },
      nemesis_wantsit = {
         text = [[「我要把%o奪回來，你這可悲的冒牌%ca。還有你的命也一樣。」]],
      },
      nexttime = {
         text = [[你又一次接近了%H。你知道%l會在那裡等著。]],
      },
      offeredit = {
         synopsis = "[%lC要你守護%o，並在你凱旋時回來。]",
         output = "text",
         text = [[當%l看見%o時，他露出微笑說道：

    做得好，%p。你把世界從必然的毀滅中拯救了出來。
    那麼現在，%o該如何處置呢？

    這些人雖然勇敢，卻無望守住它，抵擋其他術士──
    他們必定會像%n一樣察覺到它。

    帶著%o走吧，%p。它會在你的冒險中守護你，
    而你也最能守護它。你即將踏上的旅程，遠比你所知的
    更加偉大。

    記住我，%p，等你凱旋之後再回來。屆時我會告訴你
    你必須做什麼。時候到了，你自然會明白。]],
      },
      offeredit2 = {
         synopsis = "[「你保管%o吧。回到%Z去尋找護身符。」]",
         output = "text",
         text = [[%l虔敬地凝視著%o，然後又看向你。

「你現在是它的守護者了，是時候繼續尋找護身符了。%Z正等著你穿過帶你
來此的魔法傳送門歸去。」]],
      },
      othertime = {
         text = [[你再次走近%H，你心想這也許是最後一次了。]],
      },
      posthanks = {
         text = "「告訴我們，%p，你的偉大任務進行得順利嗎？」",
      },
   },
   Cav = {
      assignquest = {
         synopsis = "[找到並打倒%n，奪回%o，帶著它回來。]",
         output = "text",
         text = [[「你現在確實準備好了，%p。我要告訴你一個關於你的族人深受苦難的故事：

「你出發去進行靈境追尋後不久，洞穴就遭到了%n派來對付我們的怪物入侵。

「她自己因為體型龐大而無法攻擊我們，但她的爪牙從那時起就不斷騷擾我
們。在最初的幾次攻擊中，許多人喪命，而%n的爪牙設法偷走了%o。他們把
它帶到了%i，而我們的%g戰士沒有一個能去得了那裡。

「你必須找到%i，並在那裡從%n手中奪回%o。她守護它就像守護她得到的所
有寶藏一樣小心翼翼。但只要有了它，我們就能讓洞穴再次安全。

「拜託了，%p，為我們奪回%o，把它帶回這裡來。」]],
      },
      badalign = {
         synopsis = "[「你已不再遵循%a之道。去吧，淨化你自己。」]",
         output = "text",
         text = [[「%pC！你已背離了我的教誨。你不再如你應當的那樣遵循%a之道。我將你
逐出這些洞穴，去吧，淨化你自己。然後，你或許就能完成這項任務。」]],
      },
      badlevel = {
         synopsis = "[「%rA的經驗太淺了。等你有所長進再回來。」]",
         output = "text",
         text = [[「唉，%p，你的經驗還太淺，無法踏上我打算交給你的這種艱難任務。

「%rA根本不可能撐過找到%i所需的嚴酷考驗，更別說去面對%n本人了。

「再多冒險一些，你就會學到你所需要的技能。這是%d的旨意。」]],
      },
      discourage = {
         "「你太弱了，%c。對萬龍之母來說根本不算挑戰。」",
         "「我餓了，%r。你看起來像是道不錯的開胃菜！」",
         "「要跟我共進午餐嗎？你就是主菜，%c。」",
         "「有了%o，我天下無敵！你不可能成功的。」",
         "「你的導師%l已經失敗了。你根本不足為懼。」",
         "「你會死在這裡，%c。%rA休想打倒我。」",
         "「你，區區一個%r，竟敢挑戰%n的力量？哈！」",
         "「我是萬龍之母！你休想打倒我。」",
         "「我的爪子現在很鋒利。我要把你撕成碎片！」",
         "「%d已經拋棄你了，%c。這裡是我的領域。」",
      },
      encourage = {
         "「%nC對她自己的吐息武器免疫。你應該對她使用她自己不會用的魔法。」",
         "「當你遇上%n時，向%d祈求協助吧。」",
         "「在%ns內殿裡將無處可躲。」",
         "「對付%n，你最好的機會就是不停移動。」",
         "「別被%ns巢穴裡的巨大寶藏分了心。專心找%o。」",
         "「%oC是%n唯一真正懼怕的東西。」",
         "「別被%ns體型給騙了。她動作很快，而且據說她會使用魔法。」",
         "「我很想派一隊%gP跟你一起去，但我們需要全部的力量來保衛自己。」",
         "「記住，時時刻刻都要保持%a。這是你的力量所在。」",
         "「要是我們有一個反射護身符，這一切就不會發生了。」",
      },
      firsttime = {
         synopsis = "[你回到了%H，但這裡有些不對勁。]",
         output = "text",
         text = [[你沿著一段依稀熟悉的階梯往下走，你記得在你踏上靈境追尋時，%l曾帶你
看過這裡。

你回到了%H，但這裡似乎有些不對勁。外側洞穴那平常的煙霧與火光都不見
了，潮濕的空氣中瀰漫著一股令人不安的寂靜。]],
      },
      goal_first = {
         synopsis = "[你進入了一個巨大的洞窟。%nC就在這裡。]",
         output = "text",
         text = [[你發現自己身處一個巨大的洞窟中，牆壁打磨得十分光滑，卻仍可看出被火
焰燒灼過的痕跡。

骨頭散落一地，到處都是散亂的物品。空氣中瀰漫著令人窒息的硫磺煙味。

%nC清晰可見，但%nh似乎正在沉睡。]],
      },
      goal_next = {
         text = "你又一次來到了%n的巢穴。",
      },
      gotit = {
         synopsis = "[%oC讓你充滿了力量感。]",
         output = "text",
         text = [[當你拿起%o時，起初它似乎很沉重，但當你握住它，力量便流進了你的雙臂。

你突然感到充滿了力量，彷彿沒有任何東西能擋住你的去路。]],
      },
      guardtalk_after = {
         "「雨水回來了，大地又重新變得蒼翠。」",
         "「和平回來了，感謝%d吧！」",
         "「歡迎回來！你找到%o了嗎？」",
         "「那麼，%p，跟我們說說你和%n交戰的故事吧。」",
         "「%lC老了。也許在他升天之後，會由你來領導我們。」",
      },
      guardtalk_before = {
         "「自從巨人們封住了我們通往外面世界的路，我們就沒辦法採集到那麼多食物了。」",
         "「自從%n派來她的爪牙，我們就一直不停地在戰鬥。」",
         "「我聽說你的靈境追尋很成功。是真的嗎？」",
         "「那麼，告訴我，%p，你過得怎麼樣？」",
         "「%lC老了。我們不知道他升天之後誰會來領導我們。」",
      },
      hasamulet = {
         synopsis = "[「把護身符帶到星界%d的祭壇上獻上它。」]",
         output = "text",
         text = [[「看來你成功了，%p。

「既然彥多護身符已經是你的了，以下是你必須做的事：

「往上走，回到露天之處。屆時你所攜帶的護身符將帶你進入星界，在那裡，
%d的大神殿將其影響力散布到我們整個世界。

「在祭壇上獻上護身符。如此%d便將至高無上！」]],
      },
      killed_nemesis = {
         text = [[%nC倒向地面，她的幾顆頭顱胡亂甩動。當她死去時，一團有毒的煙霧在她
周圍翻騰而起。]],
      },
      leader_first = {
         synopsis = "[「你回來了。我們迫切需要你的幫助。」]",
         output = "text",
         text = [[「你從靈境追尋中回來了，%p。感謝%d。

「我們迫切需要你的幫助，我的%S。

「但首先，我必須看看你是否已有能力承擔我要交給你的任務。」]],
      },
      leader_last = {
         synopsis = "[「你背叛了%L之道。滾吧！」]",
         output = "text",
         text = [[「%pC！你已決定了我們的命運。你似乎無法改過自新，所以我必須另選他
人來取代你。

「滾出%H！你選擇了%C之道，而非真正的%L之道，背叛了我們。

「在我們眼中，你已不復存在。」]],
      },
      leader_next = {
         text = "「你又回到我們身邊了，%p。讓我看看你現在是否準備好了。」",
      },
      leader_other = {
         text = "「啊，%p。你終於準備好了嗎？」",
      },
      locate_first = {
         synopsis = "[你%x許多巨大的爪痕，聞到腐肉的氣味，還注意到一些骨頭。]",
         output = "text",
         text = [[你%x地上有許多巨大的爪痕。前方的地道比你以前去過的任何洞穴群裡的大
多數地道都還要寬大。

你的鼻子嗅到裡面傳來腐肉的氣味，地道兩側散落著骨頭。]],
      },
      locate_next = {
         text = "你又一次接近了%i。",
      },
      nemesis_first = {
         synopsis = "[%nC威脅要吃掉你。]",
         output = "text",
         text = [[「所以，%l的追隨者，你想闖入%n的巢穴。只有我的食物才准來這底下。準
備被吃掉吧！」]],
      },
      nemesis_next = {
         text = [[「所以，你又來面對我了，%c。從來沒有人能從我手中逃脫。現在我要殺了
你。」]],
      },
      nemesis_other = {
         text = "「你越來越煩人了，%c。準備受死吧。」",
      },
      nemesis_wantsit = {
         text = "「我要從你手中奪走%o，%c。你會死的。」",
      },
      nexttime = {
         text = "你又一次回到了%H。",
      },
      offeredit = {
         synopsis = "[「帶著%o走吧。它會在你尋找彥多護身符時幫助你。」]",
         output = "text",
         text = [[%lC瞥見你身上的%o。他微笑著說：

    你做到了！我們得救了。但我擔心%o永遠會是
    %C勢力的目標，他們會想將它據為己有。

    為了避免更多麻煩，我希望你，%p，把%o帶走。
    它會在你尋找彥多護身符時幫助你。]],
      },
      offeredit2 = {
         synopsis = "[「你現在是%o的守護者了。回到%Z去尋找護身符。]",
         output = "text",
         text = [[%l自豪地握了握%o，然後看著你。

「你現在是它的守護者了，是時候繼續尋找護身符了。%Z正等著你穿過帶你
來此的魔法傳送門歸去。」]],
      },
      othertime = {
         text = [[不知為何，你覺得這也許是你最後一次進入%H了。]],
      },
      posthanks = {
         text = [[「%pC！歡迎回來。你為%d奪回護身符的任務進行得如何？」]],
      },
   },
   Hea = {
      assignquest = {
         synopsis = "[前往%i，從%n手中奪回%o。]",
         output = "text",
         text = [[你第一次察覺到%ls臉上露出了微笑。

    「為了準備這項任務，你確實已經學會了我們所能教你的一切。
    讓我告訴你我所知道的症狀，希望你能找到治療之道。

    「不久前，可怕的%nt被眾神愚弄，以為%nh能用%o
    找到治癒衰老的方法。想想看，永恆的青春！但%nj健康，
    是靠著吸取%ni周遭之人的生命力而得來的。

    「他已經耗盡了%nj手邊的健康之人，現在%nh企圖把%nj
    影響力延伸到我們的世界。你必須從%ni手中奪回%o，
    破除這個咒語。

    「你必須穿越沼澤前往%i，再從那裡沿著小徑前往%ns
    島上巢穴。要小心。」]],
      },
      badalign = {
         synopsis = "[等你更加%a之後再回來。]",
         output = "text",
         text = [[「你已學會了許多有益的療法，但你也必須知道何種藥對何種病。這就是為
什麼%ds教誨是你訓練的一部分。

「等你醫治好你自己，再回到我們這裡來。」]],
      },
      badlevel = {
         synopsis = "[你的經驗太淺。等你成為%Ra之後再回來。]",
         output = "text",
         text = [[「唉，%p，你的經驗還太淺，無法應付這種任務的嚴酷考驗。在我能問心無
愧地派你去執行這項任務之前，你必須能運用植物學、鍊金術和獸醫方面的
知識。

「等你配戴上%Ra的雙蛇杖時再回來。」]],
      },
      discourage = {
         "「讓你試著使用%o，還不如把手術刀交給巫師！」",
         "「既然我能在%l被%lj%gP包圍時打擊他，想想看你獨自一人在這裡，我能把你怎麼樣。」",
         "「我會讓我的%Rp把你的骨灰製成藥劑。」",
         "「就在我們說話的同時，黑帝斯正在召集你的病人們來陪你。」",
         "「收拾完你之後，我也會毀掉%l。」",
         "「如果你還想離開這裡，就得先殺了我。」",
         "「我要把你的頭插在我的雙蛇杖上，讓大家都看看。」",
         "「你袋子裡沒有任何藥材能治好我這個病！」",
         "「別打得太拚命，我要的是你強壯的靈魂，不是虛弱的！」",
         "「你應該在獸醫那階段就停止學業的。」",
      },
      encourage = {
         "「記住，%p，手術前一定要洗手。」",
         "「%nC並沒有屬於%nj真正魔法。這就是%nh的弱點。」",
         "「如果你一直忠於%d，你就能運用%o的力量。」",
         "「帶上解毒劑吧。」",
         "「記住這點，%n能扭曲%o的力量，用來傷人而非治病。」",
         "「我已派人去請凱隆了，但恐怕他會來得太遲。」",
         "「也許等你回來時，蛇又會開始蛻皮了。」",
         "「就在我們說話的同時，瘟疫越來越嚴重了。快點，%p！」",
         "「%n已在這片土地上惹了許多次麻煩。是時候像根除%nh造成的疾病那樣根除%nh了。」",
         "「%n只有一隻眼睛，應該很容易就能弄瞎。記住這點。」",
      },
      firsttime = {
         synopsis = "[你回到了%H，必須找到%l。]",
         output = "text",
         text = [[是什麼魔法把你帶回了%H？新點燃的火葬堆氣味告訴你，曾在這裡施行的治
癒之力出了問題。

藥材花園裡沒有採藥人在照料，而那些過去常來求醫的平民百姓又到哪裡去
了？

你知道你必須盡快前往學院，前往%ls診療所，查明你不在時發生了什麼事。]],
      },
      goal_first = {
         synopsis = "[你抵達了%n的巢穴。從%ni手中奪走%o。]",
         output = "text",
         text = [[惡名昭彰的%n之島已在你的視線之內。即使是%l的話語，也沒讓你對眼前這
一切做好準備。

病患的哀號刺痛著你的耳朵，你硬起心腸，加緊完成你的任務。也許有了%o，
你回程時就能治好他們，但不是現在。]],
      },
      goal_next = {
         text = "你又一次%x遠處的%n之島。",
      },
      gotit = {
         synopsis = "[你感覺到%o的治癒之力，應該把它交還給%l。]",
         output = "text",
         text = [[當你拿起%o時，你感覺到它的治癒之力開始溫暖你的靈魂。你咒罵宙斯把它
從合法的主人那裡奪走，但至少你希望%l能再次善用它。]],
      },
      guardtalk_after = {
         "「你讀過那篇關於水蛭療法的新論文了嗎？」",
         "「在你的盾牌上畫個紅色雙蛇杖，怪物就不會打你了。」",
         "「你感覺怎麼樣？也許好好放個血能讓你精神好一點。」",
         "「你聽說過那個荒謬的新理論嗎？說疾病是由微小的生物引起，而不是體液失調。」",
         "「我看到你帶來了%o，現在你可以治好這場瘟疫了！」",
      },
      guardtalk_before = {
         "「你讀過那篇關於水蛭療法的新論文了嗎？」",
         "「在你的盾牌上畫個紅色雙蛇杖，怪物就不會打你了。」",
         "「我的字寫得太工整，所以他們要把我降一級。」",
         "「我聽說連%l都沒能治好凱隆。」",
         "「我們認為%n利用%nj鍊金術士和%o，在葛汗諾姆散播了一種新疾病，我們稱之為『感冒』。」",
      },
      hasamulet = {
         synopsis = "[「你奪回了護身符。前往星界，把它歸還給%d。」]",
         output = "text",
         text = [[「啊，你奪回了護身符，%p。做得好！

「現在，你應該知道你必須穿越元素界前往星界，在那裡把護身符歸還給%d。
去吧，願我們的祈禱如風一般在你背後推動你。」]],
      },
      killed_nemesis = {
         synopsis = "[%nC在%nh臨死前詛咒了你。]",
         output = "text",
         text = [[%n傷痕累累的軀體癱倒在地，喘著氣吐出最後的詛咒：

    「你打敗了我，%p，但我一定會報仇。
    怎麼報，我不會說，但這個詛咒將如同癌症一般
    纏著你。」

說完，%n便死了。]],
      },
      leader_first = {
         synopsis = "[%l因與%n的戰鬥而虛弱不堪。%lH想要檢查你。]",
         output = "text",
         text = [[%l虛弱地抬起%lj頭看著你。

「很高興再見到你，%p。我看見你眼中的擔憂，但別為我擔心。我還沒準備
好去見黑帝斯。為了抵擋%n，我們已耗盡了大部分的治癒之力。我需要你充
沛的力量來延續我們的工作。

「靠近一點，讓我把手放在你身上，判斷你是否具備完成這項使命所需的技
能。」]],
      },
      leader_last = {
         synopsis = "[你是個失敗的醫者。]",
         output = "text",
         text = [[「你辜負了我們，%p。你是個庸醫！一個騙子！

「黑帝斯要是聽到你又在毫無戒心的人身上施展你的醫術，一定會很高興。」]],
      },
      leader_next = {
         text = [[「你又回到我這裡了，%p。我感覺到每次你回來，我們這片土地的胸膜炎和
各種疾病都開始感染你。讓我們向%d祈禱，希望你在被惡劣的體液擊倒之前，
就能為你的任務做好準備。」]],
      },
      leader_other = {
         text = [[「凱隆倒下了，荷米斯倒下了，我還要告訴你什麼，才能讓你明白你的使命
有多重要！希望你這次是做好準備才來的。」]],
      },
      locate_first = {
         synopsis = "[你抵達了%i，但情況不太對勁。]",
         output = "text",
         text = [[你站在%i的入口前。建築物裡傳來奇怪的抓撓聲。

你周圍沼澤般的地面似乎散發著疾病的臭味。]],
      },
      locate_next = {
         text = "你又一次站在%i的入口前。",
      },
      nemesis_first = {
         synopsis = "[「我要奪走你的性命，然後打倒%l。」]",
         output = "text",
         text = [[「他們派你來是犯了個錯誤，%p。

「等我把你的青春加到我身上，要打倒%l就更容易了。」]],
      },
      nemesis_next = {
         text = "「跟你的病人不一樣，你好像總是會回來呢，%p！」",
      },
      nemesis_other = {
         text = "「你想要哪一種呢，%p？膿瘡、胸膜炎，還是痙攣？」",
      },
      nemesis_wantsit = {
         text = [[「我要從你手中奪回%o，%r。你別想活著逃出這裡。」]],
      },
      nexttime = {
         text = [[有了上次的經歷，你早料到會來到這裡，但你絕沒料到情況會變得這麼糟。
這次你一定要成功。]],
      },
      offeredit = {
         synopsis = "[%l觸碰了%o，並吩咐%lj%gP也這麼做，然後要你帶著它走。]",
         output = "text",
         text = [[%l一看到%o，%lh便召集了%lj%gP。

%l輕輕伸出手，觸碰了%o。他吩咐每一個聚集而來的人都照做。當大家都觸
碰完畢，%lh便對你說話。

    「既然我們已恢復了力量，就能戰勝這場瘟疫。你必須帶著
    %o，去為你接下來受召前往的世界恢復生機。
    我真希望你能騎著凱隆走完你的旅程，但我需要他幫我
    散播療方。現在就去，繼續你的旅程吧。」]],
      },
      offeredit2 = {
         synopsis = "[%l要你保管%o，回到%Z去尋找護身符。]",
         output = "text",
         text = [[%l一邊看著你，一邊小心翼翼地拿著%o。

「你現在是它的守護者了，是時候繼續尋找護身符了。%Z正等著你穿過帶你
來此的魔法傳送門歸去。」]],
      },
      othertime = {
         text = [[你又一次%x遠處的%H。

死亡與疾病的氣味瀰漫在空氣中。你不必是%Ra也知道，%n就快要勝利了。]],
      },
      posthanks = {
         text = [[「你又回到我們這裡了，%p。你不在的時候我們過得還不錯，對吧？你尋找
護身符的任務進行得如何？」]],
      },
   },
   Kni = {
      assignquest = {
         synopsis = "[Pass through %i to reach %n.  Destroy %ni and return with %o.]",
         output = "text",
         text = [["Ah, %p.  Thou art truly ready, as no %c before thee hath
been.  Hear now Our words:

"As thou noticed as thou approached %H, a great battle hath
been fought recently in these fields.  Know thou that Merlin himself
came to aid Us here as We battled the foul %n.  In the midst of that
battle, %n struck Merlin a great blow, felling him.  Then, as Our
forces were pressed back, %n stole %o.

"We eventually turned the tide, but lost many %cP in doing so.
Merlin was taken off by his apprentice, but hath not recovered.  We have
been told that so long as %n possesseth %o,
Merlin will not regain his health.

"We hereby charge thee with this most important of duties:

"Go forth from this place, to the fens, and there thou wilt find
%i.  From there, thou must track down %n.  Destroy the
beast, and return to Us %o.  Only then can
We restore Merlin to health."]],
      },
      badalign = {
         synopsis = "[Go and do penance.  Return when you are truly %a.]",
         output = "text",
         text = [["Thou dishonourest Us, %p!  Thou hast strayed from the path of
chivalry! Go from Our presence and do penance.  Only when thou art again
pure mayst thou return hence."]],
      },
      badlevel = {
         synopsis = "[You are not prepared to face %n.  Return when you are %Ra.]",
         output = "text",
         text = [["Verily, %p, thou hast done well.  That thou hast survived thus
far is a credit to thy valor, but thou art yet unprepared for
the demands required as Our Champion.  %rA, no matter how
pure, could never hope to defeat the foul %n.

"Journey forth from this place, and hone thy skills.  Return to
Our presence when thou hast attained the noble title of %R."]],
      },
      discourage = {
         "\"A mere %r can never withstand me!\"",
         "\"I shall kill thee now, and feast!\"",
         "\"Puny %c.  What manner of death dost thou wish?\"",
         "\"First thee, %p, then I shall feast upon %l.\"",
         "\"Hah!  Thou hast failed, %r.  Now thou shalt die.\"",
         "\"Die, %c.  Thou art as nothing against my might.\"",
         "\"I shall suck the marrow from thy bones, %c.\"",
         "\"Let's see...  Baked?  No.  Fried?  Nay.  Broiled?  Yea verily, that is the way I like my %c for dinner.\"",
         "\"Thy strength waneth, %p.  The time of thy death draweth near.\"",
         "\"Call upon thy precious %d, %p.  It shall not avail thee.\"",
      },
      encourage = {
         "\"Remember, %p, follow always the path of %d.\"",
         "\"Though %n is verily a mighty foe, We have confidence in thy victory.\"",
         "\"Beware, for %n hath surrounded %niself with hordes of foul creatures.\"",
         "\"Great treasure, 'tis said, is hoarded in the lair of %n.\"",
         "\"If thou possessest %o, %p, %ns magic shall therewith be thwarted.\"",
         "\"The gates of %i are guarded by forces unseen, %p. Go carefully.\"",
         "\"Return %o to Us quickly, %p.\"",
         "\"Destroy %n, %p, else %H shall surely fall.\"",
         "\"Call upon %d when thou art in need.\"",
         "\"To find %i, thou must keep thy heart pure.\"",
      },
      firsttime = {
         synopsis = "[Signs of battle include long gouges in the walls of %H.]",
         output = "text",
         text = [[You materialize in the shadows of %H.  Immediately, you notice
that something is wrong.  The fields around the castle are trampled and
withered, as if some great battle has been recently fought.

Exploring further, you %x long gouges in the walls of %H.
You know of only one creature that makes those kinds of marks...]],
      },
      goal_first = {
         synopsis = "[You %x the entrance to a cavern inside a hill.]",
         output = "text",
         text = [[As you exit the swamps, you %x before you a huge, gaping hole in the
side of a hill.  From within, you smell the foul stench of carrion.

The pools on either side of the entrance are fouled with blood, and
pieces of rusted metal and broken weapons show above the surface.]],
      },
      goal_next = {
         text = "Again, you stand at the entrance to %ns lair.",
      },
      gotit = {
         synopsis = "[You feel the magic of %o.]",
         output = "text",
         text = [[As you pick up %o, you feel its protective fields
form around your body.  You also feel a faint stirring in your mind, as
if you are in two places at once, and in the second, you are waking from
a long sleep.]],
      },
      guardtalk_after = {
         "\"Hail, %p!  Verily, thou lookest well.\"",
         "\"So, %p, didst thou find %n in the fens near %i?\"",
         "\"Worthy %p, hast thou proven thy right purpose on the body of %n?\"",
         "\"Verily, %l could have no better champion, %p.\"",
         "\"Hast thou indeed recovered %o?\"",
      },
      guardtalk_before = {
         "\"Hail, %p!  Verily, thou lookest well.\"",
         "\"There is word, %p, that %n hath been sighted in the fens near %i.\"",
         "\"Thou art our only hope now, %p.\"",
         "\"Verily, %l could have no better champion, %p.\"",
         "\"Many brave %cP died when %n attacked.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to the Astral Plane and deliver it to %d.]",
         output = "text",
         text = [["Thou hast succeeded, We see, %p!  Now thou art commanded to take
the Amulet to be sacrificed to %d in the Plane of the Astral.

"Merlin hath counseled Us that thou must travel always upwards through
the Planes of the Elements, to achieve this goal.

"Go with %d, %p."]],
      },
      killed_nemesis = {
         synopsis = "[%nC curses you as %nh dies.]",
         output = "text",
         text = [[As %n sinks to the ground, blood gushing from %nj open mouth, %nh
defiantly curses you and %l:

    "Thou hast not won yet, %r.  By the gods, I shall return
    and dog thy steps to the grave!"

%nJ tail flailing madly, %n tries to crawl towards you, but slumps
to the ground and dies in a pool of %nj own blood.]],
      },
      leader_first = {
         synopsis = "[%lC checks whether you are ready for a great undertaking.]",
         output = "text",
         text = [["Ah, %p.  We see thou hast received Our summons.
We are in dire need of thy prowess.  But first, We must needs
decide if thou art ready for this great undertaking."]],
      },
      leader_last = {
         synopsis = "[You are a disgrace as %ca.]",
         output = "text",
         text = [["Thou disgracest this noble court with thine impure presence.  We have been
lenient with thee, but no more.  Thy name shall be spoken no more.  We
hereby strip thee of thy title, thy lands, and thy standing as %ca.
Begone from Our sight!"]],
      },
      leader_next = {
         text = "\"Welcome again, %p.  We hope thou art ready now.\"",
      },
      leader_other = {
         text = "\"Once again, thou standest before Us, %p.  Art thou ready now?\"",
      },
      locate_first = {
         synopsis = "[You have reached %i and can %x a shrine.]",
         output = "text",
         text = [[You stand at the foot of %i.  Atop, you can %x a shrine.
Strange energies seem to be focused here, and the hair on the back of
your neck stands on end.]],
      },
      locate_next = {
         text = "Again, you stand at the foot of %i.",
      },
      nemesis_first = {
         synopsis = "[%nC taunts you and issues a threat against %H.]",
         output = "text",
         text = [["Hah!  Another puny %c seeks death.  I shall dine well tonight,
then tomorrow, %H shall fall!"]],
      },
      nemesis_next = {
         text = "\"Again, thou challengest me, %r?  So be it.  Thou wilt die here.\"",
      },
      nemesis_other = {
         text = "\"Thou art truly foolish, %r.  I shall dispatch thee anon.\"",
      },
      nemesis_wantsit = {
         text = [["So, thou darest touch MY property!  I shall have that bauble back,
puny %r.  Thou wilt die in agony!"]],
      },
      nexttime = {
         text = "Once again you stand in the shadows of %H.",
      },
      offeredit = {
         synopsis = "[%oC is yours now.  It will aid in your search for the Amulet.]",
         output = "text",
         text = [[As you approach %l, %lh beams at you and says:

    "Well done!  Thou art truly the Champion of %H.  We
    have received word that Merlin is recovering, and shall soon
    rejoin Us.

    "He hath instructed Us that thou art now to be the guardian of
    %o.  He feeleth that thou mayst have need of
    its powers in thine adventures.  It is Our wish that thou keepest
    %o with thee as thou searchest for the fabled
    Amulet of Yendor."]],
      },
      offeredit2 = {
         synopsis = "[You are the keeper of %o.  Return to %Z and find the Amulet.]",
         output = "text",
         text = [["Careful, %p!  %oC might break, and that would
be a tragic loss.  Thou art its keeper now, and the time hath come
to resume thy search for the Amulet.  %Z await thy
return through the magic portal that brought thee here."]],
      },
      othertime = {
         text = [[Again, you stand before %H.  You vaguely sense that this
may be the last time you stand before %l.]],
      },
      posthanks = {
         text = "\"Well met, %p.  How goeth thy search for the Amulet of Yendor?\"",
      },
   },
   Mon = {
      assignquest = {
         synopsis = "[Find %i, then continue to %ns lair.  Defeat %ni and return with %o.]",
         output = "text",
         text = [["Yes, %p.  You are truly ready now.  Attend to me and I shall
tell you of what has transpired:

"During one of the Great Meditations a short time ago, %n and
a legion of elementals invaded %H.  Many %gP
were killed, including the one bearing %o.

Now, there are barely enough %gP left to keep the elementals
at bay.

"We need you to find %i, then, from there,
travel to %ns lair.  If you can manage to defeat %n and
return %o here, we can then drive off the legions
of elementals that slay our students.

"Go with %d as your guide, %p."]],
      },
      badalign = {
         synopsis = "[You must atone.  Come back when you are worthy of %d.]",
         output = "text",
         text = [["This is terrible, %p.  You have deviated from the true path!
You know that %d requires the most strident devotion of this
order.  The %shood must stand for utmost piety.

"Go from here, atone for your sins against %d.  Return only when
you have purified yourself."]],
      },
      badlevel = {
         synopsis = "[You are not ready to face %n.  Come back when you are %Ra.]",
         output = "text",
         text = [["Alas, %p, it is not yet to be.  A mere %r could never
withstand the might of %n.  Go forth, again into the world, and
return when you have attained the post of %R."]],
      },
      discourage = {
         "\"Submit to my will, %c, and I shall spare you.\"",
         "\"Your puny powers are no match for me, %c.\"",
         "\"I shall have you turned into a zombie for my pleasure!\"",
         "\"Despair now, %r.  %d cannot help you.\"",
         "\"I shall feast upon your soul for many days, %c.\"",
         "\"Your death will be slow and painful.  That I promise!\"",
         "\"You cannot defeat %n, you fool.  I shall kill you now.\"",
         "\"Your precious %lt will be my next victim.\"",
         "\"I feel your powers failing you, %r.  You shall die now.\"",
         "\"With %o, nothing can stand in my way.\"",
      },
      encourage = {
         "\"You can prevail, if you rely on %d.\"",
         "\"Remember that %n has great magic at his command.\"",
         "\"Be pure, my %S.\"",
         "\"Beware, %i is surrounded by hordes of earth elementals.\"",
         "\"Remember your studies, and you will prevail!\"",
         "\"Acquire and wear %o if you can.  They will aid you against %n.\"",
         "\"Call upon %d when your need is greatest.  You will be answered.\"",
         "\"Remember to use the elementals' strength against them!\"",
         "\"Do not lose faith, %p.  If you do so, %n will grow stronger.\"",
         "\"Wear %o.  They will assist you in your efforts.\"",
      },
      firsttime = {
         synopsis = "[You have reached %H but something is wrong.  %lC needs your aid.]",
         output = "text",
         text = [[You find yourself standing in sight of %H.
Something is obviously wrong here.  Strange shapes lumber around
outside %H!

You realize that %l needs your assistance!]],
      },
      goal_first = {
         synopsis = "[You are surrounded by brimstone, lava, and elementals.]",
         output = "text",
         text = [[The stench of brimstone is all about you, and the elementals close in
from all sides!

Ahead, there is a small clearing amidst the bubbling pits of lava...]],
      },
      goal_next = {
         text = "Again, you have invaded %ns domain.",
      },
      gotit = {
         synopsis = "[You feel the essence of %d and realize that you should take %o to %l.]",
         output = "text",
         text = [[As you pick up %o, you feel the essence of
%d fill your soul.  You know now why %n stole %oi from
%H, for with %oi, %ca of %d could
easily defeat his plans.

You sense a message from %d.  Though not verbal, you
get the impression that you must return to %l as soon
as possible.]],
      },
      guardtalk_after = {
         "\"Greetings, honorable %r.  It is good to see you again.\"",
         "\"Ah, %p!  Our deepest gratitude for all of your help.\"",
         "\"Greetings, %s.  Perhaps you will take some time to meditate with us?\"",
         "\"With this test behind you, may %d bring you enlightenment.\"",
         "\"May %d be with you, %s.\"",
      },
      guardtalk_before = {
         "\"Greetings, honorable %r.  It is good to see you.\"",
         "\"Ah, %p!  Surely you can help us in our hour of need.\"",
         "\"Greetings, %s.  %lC has great need of your help.\"",
         "\"Alas, it seems as if even %d has deserted us.\"",
         "\"May %d be with you, %s.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to the Astral Plane and deliver it to %d.]",
         output = "text",
         text = [["You have prevailed, %p!  %d is surely with you.  Now,
you must take the Amulet, and sacrifice it on %ds altar on
the Astral Plane.  I suspect that I shall never see you again in this
life, but I hope to at %ds feet."]],
      },
      killed_nemesis = {
         synopsis = "[As %n dies, %nh threatens to return.]",
         output = "text",
         text = [[%nC gasps:

    "You have only defeated this mortal body.  Know this: my spirit
    is strong.  I shall return and reclaim what is mine!"

With that, %n expires.]],
      },
      leader_first = {
         synopsis = "[%lC checks whether you are ready for the great challenge.]",
         output = "text",
         text = [["Ah, %p, my %S.  You have returned to us at last.
A great blow has befallen our order; perhaps you can help us.
First, however, I must determine if you are prepared for this
great challenge."]],
      },
      leader_last = {
         synopsis = "[You are a heretic and have failed utterly.]",
         output = "text",
         text = [["You are a heretic, %p!  How can you, %ra, deviate so from the
teachings of %d?  Begone from this temple.  You are no longer
%sa to this order.  We will pray to %d for other assistance,
as you have failed us utterly."]],
      },
      leader_next = {
         text = "\"Again, my %S, you stand before me.  Are you ready now to help us?\"",
      },
      leader_other = {
         text = "\"Once more, %p, you stand within the sanctum.  Are you ready now?\"",
      },
      locate_first = {
         synopsis = "[You have reached %i.  %nC lurks further ahead.]",
         output = "text",
         text = [[You remember the descriptions of %i, given
to you by %l.  It is ahead that you will find
%n's trail.]],
      },
      locate_next = {
         text = "Again, you stand before %i.",
      },
      nemesis_first = {
         synopsis = "[You are no %g.  You shall never regain %o.]",
         output = "text",
         text = [["Ah, so %l has sent another %g to retrieve
%o.

"No, I see you are no %g.  Perhaps I shall have some fun today
after all.  Prepare to die, %r!  You shall never regain
%o."]],
      },
      nemesis_next = {
         text = "\"So, %r.  Again you challenge me.\"",
      },
      nemesis_other = {
         text = "\"Die now, %r.  %d has no power here to aid you.\"",
      },
      nemesis_wantsit = {
         text = "\"You shall die, %r, and I will have %o back.\"",
      },
      nexttime = {
         text = "Once again, you stand before %H.",
      },
      offeredit = {
         synopsis = "[Keep %o.  %oH will help you recover the Amulet of Yendor.]",
         output = "text",
         text = [["You have returned, %p.  And with %o, I see.
Congratulations.

"I have been in meditation, and have received direction from
a minion of %d.  %d commands that you retain
%o.  With %oi, you must recover the Amulet
of Yendor.

"Go forth, and let %d guide your steps."]],
      },
      offeredit2 = {
         synopsis = "[Keep %o and return to %Z to search for the Amulet.]",
         output = "text",
         text = [[%lC studies %o for a moment,
then returns his gaze to you.

"%oC must remain with you.  Use %oi
as you resume your search for the Amulet.
%Z await your return through the magic portal
that brought you here."]],
      },
      othertime = {
         text = [[Again you face %H.  Your intuition hints that this
may be the final time you come here.]],
      },
      posthanks = {
         text = "\"Welcome back, %p.  How is your quest for the Amulet going?\"",
      },
   },
   Pri = {
      assignquest = {
         synopsis = "[%nC invaded %H and captured %o.  Defeat %ni and retrieve %oh.]",
         output = "text",
         text = [["Yes, %p.  You are truly ready now.  Attend to me and I shall
tell you of what has transpired:

"At one of the Great Festivals a short time ago, %n and a legion
of undead invaded %H.  Many %gP were killed, including
the one carrying %o.

"As a final act of vengefulness, %n desecrated the altar here.
Without it, we could not mount a counter-attack.  Now, there are
barely enough %gP left to keep the undead at bay.

"We need you to find %i, then, from there, travel
to %ns lair.  If you can manage to defeat %n and return
%o here, we can then drive off the legions of
undead that befoul the land.

"Go with %d as your guide, %p."]],
      },
      badalign = {
         synopsis = "[You have deviated from the path.  Return when you have purified yourself.]",
         output = "text",
         text = [["This is terrible, %p.  You have deviated from the true path!
You know that %d requires the most strident devotion of this
order.  The %shood must stand for utmost piety.

"Go from here, atone for your sins against %d.  Return only when
you have purified yourself."]],
      },
      badlevel = {
         synopsis = "[%rA cannot withstand %n.  Come back when you are %Ra.]",
         output = "text",
         text = [["Alas, %p, it is not yet to be.  A mere %r could never
withstand the might of %n.  Go forth, again into the world, and return
when you have attained the post of %R."]],
      },
      discourage = {
         "\"Submit to my will, %c, and I shall spare you.\"",
         "\"Your puny powers are no match for me, %c.\"",
         "\"I shall have you turned into a zombie for my pleasure!\"",
         "\"Despair now, %r.  %d cannot help you.\"",
         "\"I shall feast upon your soul for many days, %c.\"",
         "\"Your death will be slow and painful.  That I promise!\"",
         "\"You cannot defeat %n, you fool.  I shall kill you now.\"",
         "\"Your precious %lt will be my next victim.\"",
         "\"I feel your powers failing you, %r.  You shall die now.\"",
         "\"With %o, nothing can stand in my way.\"",
      },
      encourage = {
         "\"You can prevail, if you rely on %d.\"",
         "\"Remember that %n has great magic at his command.\"",
         "\"Be pure, my %S.\"",
         "\"Beware, %i is surrounded by a great graveyard.\"",
         "\"You may be able to affect %n with magical cold.\"",
         "\"Acquire and wear %o if you can.  It will aid you against %n.\"",
         "\"Call upon %d when your need is greatest.  You will be answered.\"",
         "\"The undead legions are weakest during the daylight hours.\"",
         "\"Do not lose faith, %p.  If you do so, %n will grow stronger.\"",
         "\"Wear %o.  It will assist you against the undead.\"",
      },
      firsttime = {
         synopsis = "[You are at %H; the doors are closed.  %lC needs your help!]",
         output = "text",
         text = [[You find yourself standing in sight of %H.  Something
is obviously wrong here.  The doors to %H, which usually
stand open, are closed.  Strange human shapes shamble around
outside.

You realize that %l needs your assistance!]],
      },
      goal_first = {
         synopsis = "[The stench of brimstone surrounds you, the shrieks and moans are endless.]",
         output = "text",
         text = [[The stench of brimstone is all about you, and the shrieks and moans
of tortured souls assault your psyche.

Ahead, there is a small clearing amidst the bubbling pits of lava...]],
      },
      goal_next = {
         text = "Again, you have invaded %ns domain.",
      },
      gotit = {
         synopsis = "[You feel %d as you pick up %o; return %oh to %l.]",
         output = "text",
         text = [[As you pick up %o, you feel the essence of
%d fill your soul.  You know now why %n stole it from
%H, for with it, %ca of %d could
easily defeat his plans.

You sense a message from %d.  Though not verbal, you
get the impression that you must return to %l as soon
as possible.]],
      },
      guardtalk_after = {
         "\"Greetings, %r.  It is good to see you again.\"",
         "\"Ah, %p!  Our deepest gratitude for all of your help.\"",
         "\"Welcome back, %s!  With %o, no undead can stand against us.\"",
         "\"Praise be to %d, for delivering us from %n.\"",
         "\"May %d be with you, %s.\"",
      },
      guardtalk_before = {
         "\"Greetings, honored %r.  It is good to see you.\"",
         "\"Ah, %p!  Surely you can help us in our hour of need.\"",
         "\"Greetings, %s.  %lC has great need of your help.\"",
         "\"Alas, it seems as if even %d has deserted us.\"",
         "\"May %d be with you, %s.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to the Astral Plane and offer it on %ds altar.]",
         output = "text",
         text = [["You have prevailed, %p!  %d is surely with you.  Now,
you must take the amulet, and sacrifice it on %ds altar on
the Astral Plane.  I suspect that I shall never see you again in this
life, but I hope to at %ds feet."]],
      },
      killed_nemesis = {
         synopsis = "[%nC dies.  Moloch is aware of you and angry at %n.]",
         output = "text",
         text = [[You feel a wrenching shift in the ether as %ns body dissolves
into a cloud of noxious gas.

Suddenly, a voice booms out:

    "Thou hast defeated the least of my minions, %r.
    Know now that Moloch is aware of thy presence.
    As for thee, %n, I shall deal with thy failure
    at my leisure."

You then hear the voice of %n, screaming in terror...]],
      },
      leader_first = {
         synopsis = "[You have returned and we need your help.  Are you ready?]",
         output = "text",
         text = [["Ah, %p, my %S.  You have returned to us at last.
A great blow has befallen our order; perhaps you can help us.
First, however, I must determine if you are prepared for this
great challenge."]],
      },
      leader_last = {
         synopsis = "[You are a heretic who has deviated from the teachings of %d.]",
         output = "text",
         text = [["You are a heretic, %p!  How can you, %ra, deviate so from the
teachings of %d?  Begone from this temple.  You are no longer
%sa to this order.  We will pray to %d for other assistance,
as you have failed us utterly."]],
      },
      leader_next = {
         text = "\"Again, my %S, you stand before me.  Are you ready now to help us?\"",
      },
      leader_other = {
         text = "\"Once more, %p, you stand within the sanctum.  Are you ready now?\"",
      },
      locate_first = {
         synopsis = "[You have found %i.  The trail to %n lies ahead.]",
         output = "text",
         text = [[You stand facing a large graveyard.  The sky above is filled with clouds
that seem to get thicker closer to the center.  You sense the presence of
undead in larger numbers than you have ever encountered before.

You remember the descriptions of %i, given to you by
%l.  It is ahead that you will find %ns trail.]],
      },
      locate_next = {
         text = "Again, you stand before %i.",
      },
      nemesis_first = {
         synopsis = "[%lC has sent you, but you are no %gC.  I shall destroy you.]",
         output = "text",
         text = [["Ah, so %l has sent another %gC to retrieve
%o.

"No, I see you are no %gC.  Perhaps I shall have some fun today
after all.  Prepare to die, %r!  You shall never regain
%o."]],
      },
      nemesis_next = {
         text = "\"So, %r.  Again you challenge me.\"",
      },
      nemesis_other = {
         text = "\"Die now, %r.  %d has no power here to aid you.\"",
      },
      nemesis_wantsit = {
         text = "\"You shall die, %r, and I will have %o back.\"",
      },
      nexttime = {
         text = "Once again, you stand before %H.",
      },
      offeredit = {
         synopsis = "[Congratulations, %p.  Keep %o; go and recover the Amulet.]",
         output = "text",
         text = [["You have returned, %p.  And with %o, I see.
Congratulations.

"I have been in meditation, and have received direction from
a minion of %d.  %d commands that you retain
%o.  With it, you must recover the Amulet
of Yendor.

"Go forth, and let %d guide your steps."]],
      },
      offeredit2 = {
         synopsis = "[%oC is yours now.  Return to %Z and find the Amulet.]",
         output = "text",
         text = [[%lC reiterates that %o is yours now.

"The time has come to resume your search for the Amulet.
%Z await your return through the magic portal
that brought you here."]],
      },
      othertime = {
         text = [[Again you face %H.  Your intuition hints that this may be
the final time you come here.]],
      },
      posthanks = {
         text = "\"Welcome back, %p.  How is your quest for the Amulet going?\"",
      },
   },
   Ran = {
      assignquest = {
         synopsis = "[%nC has stolen %o.  Infiltrate %i and retrieve %oh for us.]",
         output = "text",
         text = [["You are indeed ready, %p.  I shall tell you what has transpired,
and why we so desperately need your help:

"A short time ago, the mountain centaurs to the east invaded
and enslaved the plains centaurs in this area.  The local
leader is now only a figurehead, and serves %n.

"During our last gathering of worship here, we were beset by hordes of
hostile centaurs, as you witnessed.  In the first onslaught a group,
headed by %n %niself, managed to breach the grove and steal
%o.

"Since then, we have been besieged.  We do not know how much longer
we will be able to maintain our magical barriers.

"If we are to survive, you, %p, must infiltrate
%i.  There, you will find a pathway down, to the
underground cavern of %n.  He has always coveted
%o, and will surely keep it.

"Recover %o for us, %p!  Only then will %d be safe."]],
      },
      badalign = {
         synopsis = "[You are not sufficiently %a.  Come back when you have purified yourself.]",
         output = "text",
         text = [["You have strayed, %p!  You know that %d requires that
we maintain a pure devotion to things %a!

"You must go from us.  Return when you have purified yourself."]],
      },
      badlevel = {
         synopsis = "[You are too inexperienced.  Come back when you are %Ra.]",
         output = "text",
         text = [["%p, you are yet too inexperienced to withstand the demands of that
which we need you to do.  %RA might just be able to do this thing.

"Return to us when you have learned more, my %S."]],
      },
      discourage = {
         "\"Your %d is nothing, %c.  You are mine now!\"",
         "\"Run away little %c!  You can never hope to defeat %n!\"",
         "\"My servants will rip you to shreds!\"",
         "\"I shall display your head as a trophy.  What do you think about that wall?\"",
         "\"I shall break your %ls grove, and destroy all the %gP!\"",
         "\"%d has abandoned you, %c.  You are doomed.\"",
         "\"%rA?  %lC sends a mere %r against me?  Hah!\"",
         "\"%lC has failed, %c.  %oC will never leave here.\"",
         "\"You really think you can defeat me, eh %c?  You are wrong!\"",
         "\"You weaken, %c.  I shall kill you now.\"",
      },
      encourage = {
         "\"It is rumored that the Forest and Mountain Centaurs have resolved their ancient feud and now band together against us.\"",
         "\"%nC is strong, and very smart.\"",
         "\"Use %o, when you find it.  It will help you survive to reach us.\"",
         "\"Remember, let %d be your guide.\"",
         "\"Call upon %d when you face %n. The very act of doing so will infuriate him, and give you advantage.\"",
         "\"%n and his kind have always hated us.\"",
         "\"We cannot hold the grove much longer, %p.  Hurry!\"",
         "\"To infiltrate %i, you must be very stealthy.\"",
         "\"Remember that %n is a braggart.  Trust not what he says.\"",
         "\"You can triumph, %p, if you trust in %d.\"",
      },
      firsttime = {
         synopsis = "[The ancient forest grove is surrounded by centaurs.]",
         output = "text",
         text = [[You arrive in familiar surroundings.  In the distance, you %x the
ancient forest grove, the place of worship to %d.

Something is wrong, though.  Surrounding the grove are centaurs!
And they've noticed you!]],
      },
      goal_first = {
         synopsis = "[You descend into a subterranean complex.  Hooves clatter in the distance.]",
         output = "text",
         text = [[You descend into a weird place, in which roughly cut cave-like walls
join with smooth, finished ones, as if someone was in the midst of
finishing off the construction of a subterranean complex.

Off in the distance, you hear a sound like the clattering of many
hooves on rock.]],
      },
      goal_next = {
         text = "Once again, you enter the distorted castle of %n.",
      },
      gotit = {
         synopsis = "[You pick up %o and feel power.  It's time to return %oh to %l.]",
         output = "text",
         text = [[As you pick up %o, it seems to glow, and a warmth
fills you completely.  You realize that its power is what has protected
your %sp against their enemies for so long.

You must now return it to %l without delay -- their lives depend
on your speed.]],
      },
      guardtalk_after = {
         "\"%pC!  I have not seen you in many moons.  How do you fare?\"",
         "\"Birdsong has returned to the grove, surely this means you have defeated %n.\"",
         "\"%lC seems to have regained some of his strength.\"",
         "\"So, tell us how you entered %i, in case some new evil arises there.\"",
         "\"Is that truly %o that I see you carrying?\"",
      },
      guardtalk_before = {
         "\"%pC!  I have not seen you in many moons.  How do you fare?\"",
         "\"%nC continues to threaten the grove.  But we hold fast.\"",
         "\"%lC is growing weak.  The magic required to defend the grove drains us.\"",
         "\"Remember %i is hard to enter.  Beware the distraction of leatherwings.\"",
         "\"We must regain %o.  Without it we will be overrun.\"",
      },
      hasamulet = {
         synopsis = "[You have the Amulet!  Take it to the Astral Plane and offer it to %d.]",
         output = "text",
         text = [["You have it!  You have recovered the Amulet of Yendor!
Now attend to me, %p, and I will tell you what must be done:

"The Amulet has within it magic, the capability to transport you to
the Astral Plane, where the primary circle of %d resides.

"To activate this magic, you must travel upwards as far as you can.
When you reach the temple, sacrifice the Amulet to %d.

"Thus will you fulfill your destiny."]],
      },
      killed_nemesis = {
         synopsis = "[%nC curses you as %nh dies.]",
         output = "text",
         text = [[%nC collapses to the ground, cursing you and %l, then says:

    "You have defeated me, %r!  But I curse you one final time, with
    my dying breath!  You shall die before you leave my castle!"]],
      },
      leader_first = {
         synopsis = "[You have returned, %p.  We need your help.  Are you ready?]",
         output = "text",
         text = [["%pC!  You have returned!  Thank %d.

"We have great need of you.  But first, I must see if you have the
required abilities to take on this responsibility."]],
      },
      leader_last = {
         synopsis = "[You are not sufficiently %a.  We renounce your %shood.]",
         output = "text",
         text = [["%pC!  You have doomed us all.  You fairly radiate %L influences
and weaken the power we have raised in this grove as a result!

"Begone!  We renounce your %shood with us!  You are an outcast now!"]],
      },
      leader_next = {
         text = "\"Once again, %p, you stand in our midst.  Are you ready now?\"",
      },
      leader_other = {
         text = "\"Ah, you are here again, %p.  Allow me to determine your readiness...\"",
      },
      locate_first = {
         synopsis = "[This is %i.  There are bats nearby.  Beware the wumpus!]",
         output = "text",
         text = [[This must be %i.

You are in a cave built of many different rooms, all interconnected
by tunnels.  Your quest is to find and shoot the evil wumpus that
resides elsewhere in the cave without running into any bottomless
pits or using up your limited supply of arrows.  Good luck.

You are in room 9 of the cave.  There are tunnels to rooms
5, 8, and 10.
*rustle* *rustle* (must be bats nearby.)
*sniff* (I can smell the evil wumpus nearby!)]],
      },
      locate_next = {
         synopsis = "[You are in %i.  There are pits.  There are bats nearby.]",
         output = "text",
         text = [[Once again, you descend into %i.

*whoosh* (I feel a draft from some pits.)
*rustle* *rustle* (must be bats nearby.)]],
      },
      nemesis_first = {
         synopsis = "[You have come to recover %o, but I shall keep %oh and you shall die.]",
         output = "text",
         text = [["So, %c.  %lC has sent you to recover %o.

"Well, I shall keep that bauble.  It pleases me.  You, %c, shall die."]],
      },
      nemesis_next = {
         text = "\"Back again, eh?  Well, a mere %r is no threat to me!  Die, %c!\"",
      },
      nemesis_other = {
         text = "\"You haven't learned your lesson, %c.  You can't kill me!  You shall die now.\"",
      },
      nemesis_wantsit = {
         text = [["I shall have %o from you, %r.  Then I shall
kill you."]],
      },
      nexttime = {
         text = "Once again, you stand before %H.",
      },
      offeredit = {
         synopsis = "[You have succeeded.  Take %o with you as you go to find the Amulet.]",
         output = "text",
         text = [["%pC!  You have succeeded!  I feared it was not possible!

"You have returned with %o!

"I fear, now, that the Centaurs will regroup and plot yet another raid.
This will take some time, but if you can recover the Amulet of Yendor
for %d before that happens, we will be eternally safe.

"Take %o with you.  It will aid in your quest for
the Amulet."]],
      },
      offeredit2 = {
         synopsis = "[You are the keeper of %o now.  Go and find the Amulet.]",
         output = "text",
         text = [[%l flexes %o reverently.

"With this wondrous bow, one need never run out of arrows.
You are its keeper now, and the time has come to resume your
search for the Amulet.  %Z await your return
through the magic portal that brought you here."]],
      },
      othertime = {
         text = [[You have the oddest feeling that this may be the last time you
are to enter %H.]],
      },
      posthanks = {
         text = [["Welcome, %p.  How have you fared on your quest for the Amulet
of Yendor?"]],
      },
   },
   Rog = {
      assignquest = {
         synopsis = "[Get %o from %n and bring it to %l.]",
         output = "text",
         text = [["Will everyone not going to retrieve %o from that
jerk, %n, take one step backwards.  Good choice,
%p, because I was going to send you anyway.  My other %gp
are too valuable to me.

"Here's the deal.  I want %o, %n
has %o.  You are going to get %o
and bring it back to me.  So simple an assignment even you can understand
it."]],
      },
      badalign = {
         synopsis = "[Come back when you are really %a.]",
         output = "text",
         text = [["Maybe I should chain you to my perch here for a while.  Perhaps watching
real %a men at work will bring some sense back to you.  I don't
think I could stand the sight of you for that long though.  Come back
when you can be trusted to act properly."]],
      },
      badlevel = {
         synopsis = "[%rA is not adequately trained to handle this job.]",
         output = "text",
         text = [["In the time that you've been gone you've only been able to master the
arts of %ra?  I've trained ten times again as many %Rp
in that time.  Maybe I should send one of them, no?  Where would that
leave you, %p?  Oh yeah, I remember, I was going to kill you!"]],
      },
      discourage = {
         "\"May I suggest a compromise.  Are you interested in gold or gems?\"",
         "\"Please don't force me to kill you.\"",
         "\"Grim times are upon us all.  Will you not see reason?\"",
         "\"I knew %l, and you're no %lt, thankfully.\"",
         "\"It is a shame that we are not meeting under more pleasant circumstances.\"",
         "\"I was once like you are now, %p.  Believe in me -- our way is better.\"",
         "\"Stay with me, and I will make you %os guardian.\"",
         "\"When you return, with or without %o, %l will have you killed.\"",
         "\"Do not be fooled; I am prepared to kill to defend %o.\"",
         "\"I can reunite you with the Twain.  Oh, the stories you can swap.\"",
      },
      encourage = {
         "\"You don't seem to understand, %o isn't here so neither should you be!\"",
         "\"May %d curse you with lead fingers.  Get going!\"",
         "\"We don't have all year.  GET GOING!\"",
         "\"How would you like a scar necklace?  I'm just the jeweler to do it!\"",
         "\"Lazy S.O.B.  Maybe I should call up someone else...\"",
         "\"Maybe I should open your skull and see if my instructions are inside?\"",
         "\"This is not a task you can complete in the afterlife, you know.\"",
         "\"Inside every living person is a dead person trying to get out, and I have your key!\"",
         "\"We're almost out of hell-hound chow, so why don't you just get moving!\"",
         "\"You know, %o isn't going to come when you whistle.  You must get it yourself.\"",
      },
      firsttime = {
         synopsis = "[You are in Ransmannsby, where you trained.  Find %l.]",
         output = "text",
         text = [[Unexpectedly, you find yourself back in Ransmannsby, where you trained to
be a thief.  Quickly you make the guild sign, hoping that you AND word
of your arrival reach %ls den.]],
      },
      goal_first = {
         synopsis = "[You sense %o.]",
         output = "text",
         text = [[You feel a great swelling up of courage, sensing the presence of
%o.  Or is it fear?]],
      },
      goal_next = {
         text = "The hairs on the back of your neck whisper -- it's fear.",
      },
      gotit = {
         synopsis = "[You pick up %o and know that %l should not have it.]",
         output = "text",
         text = [[As you pick up %o, the hairs on the back of your
neck fall out.  At once you realize why %n was
willing to die to keep it out of %ls hands.  Somehow
you know that you must do likewise.]],
      },
      guardtalk_after = {
         "\"I was sure wrong about Lady Tyvefelle's house; I barely got away with my life and lost my lock pick in the process.\"",
         "\"You're back?  Even the Twain don't come back anymore.\"",
         "\"Can you spare an old cutpurse a zorkmid for some grog?\"",
         "\"Fritz tried to join the other side, and now he's hell-hound chow.\"",
         "\"Be careful what you steal, I hear the boss has perfected turning rocks into worthless pieces of glass.\"",
      },
      guardtalk_before = {
         "\"I hear that Lady Tyvefelle's household is lightly guarded.\"",
         "\"You're back?  Even the Twain don't come back anymore.\"",
         "\"Can you spare an old cutpurse a zorkmid for some grog?\"",
         "\"Fritz tried to join the other side, and now he's hell-hound chow.\"",
         "\"Be careful what you steal, I hear the boss has perfected turning rocks into worthless pieces of glass.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to the Astral Plane and find %ds temple.]",
         output = "text",
         text = [["I see that with your abilities, and my brains, we could rule this world.

"All that we would need to be all-powerful is for you to take that little
trinket you've got there up to the Astral Plane.  From there, %d will
show you what to do with it.  Once that's done, we will be invincible!"]],
      },
      killed_nemesis = {
         synopsis = "[Before dying, %n tells you to use the %o wisely.]",
         output = "text",
         text = [["I know what you are thinking, %p.  It is not too late for you
to use %o wisely.  For the sake of your guild
%sp, do what is right."

You sit and wait for death to come for %n, and then you
brace yourself for your next meeting with %l!]],
      },
      leader_first = {
         synopsis = "[You owe back dues to your guild.  You can pay them off if you're up to the job.]",
         output = "text",
         text = [["Well, look who it is boys -- %p has come home.  You seem to have
fallen behind in your dues.  I should kill you as an example to these
other worthless cutpurses, but I have a better plan.  If you are ready
maybe you could work off your back dues by performing a little job for
me.  Let us just see if you are ready..."]],
      },
      leader_last = {
         synopsis = "[You must go.]",
         output = "text",
         text = [["Well %gp, it looks like our friend has forgotten who is the boss
around here.  Our friend seems to think that %rp have been put in
charge.  Wrong.  DEAD WRONG!"

Your sudden shift in surroundings prevents you from hearing the end
of %ls curse.]],
      },
      leader_next = {
         synopsis = "[Are you stupid or are you ready?]",
         output = "text",
         text = [["Well, I didn't expect to see you back.  It shows that you are either stupid,
or you are finally ready to accept my offer.  Let us hope for your sake it
isn't stupidity that brings you back."]],
      },
      leader_other = {
         text = [["Did you perhaps mistake me for some other %lt?  You must
think me as stupid as your behavior.  I warn you not to try my patience."]],
      },
      locate_first = {
         text = "Those damn little hairs tell you that you are nearer to %o.",
      },
      locate_next = {
         text = "Not wanting to face %l without having stolen %o, you continue.",
      },
      nemesis_first = {
         text = "\"Ah!  You must be %ls ... er, `hero'.  A pleasure to meet you.\"",
      },
      nemesis_next = {
         text = "\"We meet again.  Please reconsider your actions.\"",
      },
      nemesis_other = {
         synopsis = "[You cannot trust %l.]",
         output = "text",
         text = [["Surely, %p, you have learned that you cannot trust any bargains
that %l has made.  I can show you how to continue on
your quest without having to run into him again."]],
      },
      nemesis_wantsit = {
         synopsis = "[%lC should not have %o.]",
         output = "text",
         text = [["Please, think for a moment about what you are doing.  Do you truly
believe that %d would want %l to have
%o?"]],
      },
      nexttime = {
         text = [[Once again, you find yourself back in Ransmannsby.  Fond memories are
replaced by fear, knowing that %l is waiting for you.]],
      },
      offeredit = {
         synopsis = "[Take %o with you and go.]",
         output = "text",
         text = [["Well, I'll be damned.  You got it.  I am proud of you, a fine %r
you've turned out to be.

"While you were gone I got to thinking, you and %o
together could bring me more treasure than either of you apart, so why don't
you take it with you.  All I ask is a cut of whatever loot you come by.
That is a better deal than I offered %n.

"But, you see what happened to %n when he refused.
Don't make me find another to send after you this time."]],
      },
      offeredit2 = {
         synopsis = "[Take %o and acquire the Amulet.]",
         output = "text",
         text = [[%lC seems tempted to swap %o for
the mundane one you detect in his pocket, but noticing your alertness,
evidently chickens out.

"Go filch the Amulet before someone else beats you to it.
%Z are back the way you came, through the magic portal."]],
      },
      othertime = {
         text = [[You rub your hands through your hair, hoping that the little ones on
the back of your neck stay down, and prepare yourself for your meeting
with %l.]],
      },
      posthanks = {
         synopsis = "[How about trading %o for something?]",
         output = "text",
         text = [["Quite the little thief, aren't we, %p.  Can I interest you in a
swap for %o?  Look around, anything in the keep
is yours for the asking."]],
      },
   },
   Sam = {
      assignquest = {
         synopsis = "[You must enter %i, then regain %o from %n.]",
         output = "text",
         text = [["Domo %p-san, indeed you are ready.  I can now tell you what
it is that I require of you.

"The daimyo, %n, has betrayed us.  He has stolen from us
%o and taken it to his donjon deep within
%i.

"If I cannot show the emperor %o when he comes
for the festival he will know that I have failed in my duty, and
request that I commit seppuku.

"You must gain entrance to %i and retrieve the
emperor's property.  Be quick!  The emperor will be here for the
cha-no-you in 5 sticks.

"Wakarimasu ka?"]],
      },
      badalign = {
         synopsis = "[When you can think %a and act %a then return.]",
         output = "text",
         text = [["%p-san, you would do better to join the kyokaku.

"You have skills, but until you can call upon the bushido to know when and
how to use them you are not samurai.  When you can think %a and
act %a then return."]],
      },
      badlevel = {
         synopsis = "[\"I require %Ra to defeat %n.  Return when you are ready.\"]",
         output = "text",
         text = [["%p-san, you have learned well and honored your family.
I require the skills of %Ra in order to defeat %n.
Go and seek out teachers.  Learn what they have learned.  When you
are ready, return to me."]],
      },
      discourage = {
         "\"Ahh, I finally meet the daimyo of the kyokaku!\"",
         "\"There is no honor for me in your death.\"",
         "\"You know that I cannot resash my swords until they have killed.\"",
         "\"Your presence only compounds the dishonor of %l in not coming %liself.\"",
         "\"I will make tea with your hair and serve it to %l.\"",
         "\"Your fear shows in your eyes, coward!\"",
         "\"I have not heard of you, %p-san; has your life been that unworthy?\"",
         "\"If you will not obey me, you will die.\"",
         "\"Kneel now and make the two cuts of honor.  I will tell your %sp of your honorable death.\"",
         "\"Your master was a poor teacher.  You will pay for his mistakes in your teaching.\"",
      },
      encourage = {
         "\"To defeat %n you must overcome the seven emotions: hate, adoration, joy, anxiety, anger, grief, and fear.\"",
         "\"Remember your honor is my honor, you perform in my name.\"",
         "\"I will go to the temple and burn incense for your safe return.\"",
         "\"Sayonara.\"",
         "\"There can be honor in defeat, but no gain.\"",
         "\"Your kami must be strong in order to succeed.\"",
         "\"You are indeed a worthy %R, but now you must be a worthy samurai.\"",
         "\"If you fail, %n will be like a tai-fun on the land.\"",
         "\"If you are truly %a, %d will listen.\"",
         "\"Sharpen your swords and your wits for the task before you.\"",
      },
      firsttime = {
         synopsis = "[The banner of %n flies above town.  What has happened to %l?]",
         output = "text",
         text = [[Even before your senses adjust, you recognize the kami of
%H.

You %x the standard of your teki, %n, flying above
the town.  How could such a thing have happened?  Why are ninja
wandering freely; where are the samurai of your daimyo, %l?

You quickly say a prayer to Izanagi and Izanami and walk towards
town.]],
      },
      goal_alt = {
         text = "As you arrive once again at the home of %n.",
      },
      goal_first = {
         synopsis = "[You feel the taunts %n, but after offering a prayer to %d, you proceed.]",
         output = "text",
         text = [[In your mind, you hear the taunts of %n.

You become like the rice plant and bend to the ground, offering a
prayer to %d.  But when the wind has passed, you stand
proudly again.  Putting your kami in the hands of fate, you advance.]],
      },
      goal_next = {
         text = [[As you arrive once again at the home of %n, your thoughts
turn only to %o.]],
      },
      gotit = {
         synopsis = "[You feel the power of %o and are humbled.]",
         output = "text",
         text = [[As you pick up %o, you feel the strength of its karma.
You realize at once why so many good samurai had to die to defend it.
You are humbled knowing that you hold one of the artifacts of the
sun goddess.]],
      },
      guardtalk_after = {
         "\"Come, join us in celebrating with some sake.\"",
         "\"Ikaga desu ka?\"",
         "\"You have brought our clan and %l much honor.\"",
         "\"Please %r, sit for a while and tell us how you overcame the Ninja.\"",
         "\"%lC still lives!  You have saved us from becoming ronin.\"",
      },
      guardtalk_before = {
         "\"To succeed, you must walk like a butterfly on the wind.\"",
         "\"Ikaga desu ka?\"",
         "\"I fear for The Land of The Gods.\"",
         "\"%nC has hired the Ninja -- be careful.\"",
         "\"If %o is not returned, we will all be ronin.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to the Astral Plane to finish your task.]",
         output = "text",
         text = [["Ah, %p-sama.  You have wasted your efforts returning home.
Now that you are in possession of the Amulet, you are honor-bound to
finish the quest you have undertaken.  There will be plenty of time
for saki and stories when you have finished.

"Go now, and may our prayers be a wind at your back."]],
      },
      killed_nemesis = {
         synopsis = "[%nC dies without honor.]",
         output = "text",
         text = [[Your healing skills tell you that %ns wounds are mortal.

You know that the bushido tells you to finish him and let his kami
die with honor, but the thought of so many samurai dead due to this
man's dishonor prevents you from giving the final blow.

You order that his unwashed head be given to the crows and his body
thrown into the sea.]],
      },
      leader_first = {
         synopsis = "[%lC needs someone to lead %lj samurai against %n.  Are you ready?]",
         output = "text",
         text = [["Ah, %p-san, it is good to see you again.  I need someone who can
lead my samurai against %n.  If you are ready, you will be
that person."]],
      },
      leader_last = {
         synopsis = "[Leave and do not come back.]",
         output = "text",
         text = [["You are no longer my samurai, %p.

"Hara-kiri is denied.  You are ordered to shave your head and then to
become a monk.  Your fief and family are forfeit.  Wakarimasu ka?"]],
      },
      leader_next = {
         text = [["Once again, %p-san, you kneel before me.  Are you yet capable of
being my vassal?"]],
      },
      leader_other = {
         synopsis = "[Are you truly a samurai?]",
         output = "text",
         text = [["You begin to test my matsu, %p-san.
If you cannot determine what I want in a samurai, how can I rely on you
to figure out what I need from a samurai?"]],
      },
      locate_first = {
         text = [[You instinctively reach for your swords.  You do not recognize the
lay of this land, but you know that your teki are everywhere.]],
      },
      locate_next = {
         text = [[Thankful that your %sp at %H cannot see
your fear, you prepare again to advance.]],
      },
      nemesis_first = {
         text = [["Ah, so it is to be you, %p-san.  I offer you seppuku.
I will be your second if you wish."]],
      },
      nemesis_next = {
         text = [["I have offered you the honorable exit.  Now I will have your
head to send unwashed to %l."]],
      },
      nemesis_other = {
         text = "\"After I have dispatched you, I will curse your kami.\"",
      },
      nemesis_wantsit = {
         text = [["You have fought my samurai; surely you must know that you
will not be able to take %o back to
%H."]],
      },
      nexttime = {
         text = "Once again, you are back at %H.",
      },
      offeredit = {
         synopsis = "[The emperor wants you to take %o and recover the Amulet.]",
         output = "text",
         text = [[As you bow before %l, he welcomes you:

    "You have brought your family great honor, %p-sama.

    "While you have been gone the emperor's advisors have discovered in
    the ancient texts that the karma of the samurai who seeks to recover
    the Amulet and the karma of %o are joined
    as the seasons join to make a year.

    "Because you have shown such fidelity, the emperor requests
    that you take leave of other obligations and continue on the
    road that fate has set your feet upon.  I would consider it
    an honor if you would allow me to watch your household until
    you return with the Amulet."

With that, %l bows, and places his sword atop
%o.]],
      },
      offeredit2 = {
         synopsis = "[Take %o, return to %Z, and recover the Amulet.]",
         output = "text",
         text = [[%l holds %o tightly for a moment, then returns
his gaze to you.

"The time is ripe to recover the Amulet.  Return to %Z
through the magic portal that transported you here so that you may
achieve the destiny which awaits you."]],
      },
      othertime = {
         synopsis = "[%HC is threatened by %n.]",
         output = "text",
         text = [[You are back at %H.

Instantly you sense a subtle change in your karma.  You seem to know that
if you do not succeed in your quest, %n will have destroyed
the kami of %H before you return again.]],
      },
      posthanks = {
         text = "%lC bows.  \"%p-sama, tell us of your search for the Amulet.\"",
      },
   },
   Tou = {
      assignquest = {
         synopsis = "[Enter %i and recover %o from %n.]",
         output = "text",
         text = [["You have indeed proven yourself a worthy %c, %p.

"But now your kinfolk and I must ask you to put aside your travels and
help us in our time of need.  After you left us we elected a new mayor,
%n.  He proved to be a most heinous and vile creature.

"Soon after taking office he absconded with %o
and fled town, leaving behind his henchmen to rule over us.  In order
for us to regain control of our town, you must enter %i
and recover %o.

"Do not be distracted on your quest.  If you do not return quickly I fear
that all will be lost.  Let us both pray now that %d will guide you
and keep you safe."]],
      },
      badalign = {
         synopsis = "[You are not sufficiently %a.  Return when you are.]",
         output = "text",
         text = [["It would be an affront to %d to have one not true to the
%a path undertake her bidding.

"You must not return to us until you have purified yourself of these
bad influences on your actions.  Remember, only by following the %a
path can you hope to overcome the obstacles you will face."]],
      },
      badlevel = {
         synopsis = "[Return when you are %Ra.]",
         output = "text",
         text = [["There is still too much that you have to learn before you can undertake
the next step.  Return to us as a proven %R, and perhaps then
you will be ready.

"Go back now, and may the teachings of %d serve you well."]],
      },
      discourage = {
         "\"I defeated %l and I will defeat you, %p.\"",
         "\"Where is %d now!  You must realize no one can help you here.\"",
         "\"Beg for mercy now and I may be lenient on you.\"",
         "\"If you were not so %a, you might have stood a chance.\"",
         "\"Vengeance is mine at last, %p.\"",
         "\"I only wish that %l had a more worthy %r to send against me.\"",
         "\"With %o in my possession you cannot hope to defeat me.\"",
         "\"%nC has never been defeated, NEVER!\"",
         "\"Are you truly the best %H has to send against me?  I pity %l.\"",
         "\"How do you spell %p?  I want to ensure the marker on your grave is correct as a warning to your %sp.\"",
      },
      encourage = {
         "\"Do not be fooled by the false promises of %n.\"",
         "\"To enter %i you must pass many traps.\"",
         "\"If you do not return with %o, your quest will be in vain.\"",
         "\"Do not be afraid to call upon %d if you truly need help.\"",
         "\"If you do not destroy %n, he will follow you back here!\"",
         "\"Take %o from %n and you may be able to defeat him.\"",
         "\"You must hurry, %p!\"",
         "\"You are like %Sa to me, %p.  Do not let me down.\"",
         "\"If you are %a at all times you may succeed, %p.\"",
         "\"Let all who meet you on your journey know that you are on a quest for %l and grant safe passage.\"",
      },
      firsttime = {
         synopsis = "[You find yourself back at %H, but the quiet is ominous.]",
         output = "text",
         text = [[You breathe a sigh of relief as you find yourself back in the familiar
surroundings of %H.

You quickly notice that things do not appear the way they did when you
left.  The town is dark and quiet.  There are no sounds coming from
behind the town walls, and no campfires burning in the fields.  As a
matter of fact, you do not %x any movement in the fields at all, and
the crops seem as though they have been untended for many weeks.]],
      },
      goal_alt = {
         text = "You have returned to %ns lair.",
      },
      goal_first = {
         text = "You sense the presence of %o.",
      },
      goal_next = {
         text = [[You gain confidence, knowing that you may soon be united with
%o.]],
      },
      gotit = {
         synopsis = "[You pick up %o and feel relief.  Return it to %l.]",
         output = "text",
         text = [[As you pick up %o, you feel a great
weight has been lifted from your shoulders.  Your only thoughts are
to quickly return to %H and find %l.]],
      },
      guardtalk_after = {
         "\"Gehennom on 5 zorkmids a day -- more like 500 a day if you ask me.\"",
         "\"Do you know where I could find some nice postcards of The Gnomish Mines?\"",
         "\"Have you tried the weird toilets?\"",
         "\"If you stick around, I'll show you the pictures from my latest trip.\"",
         "\"Did you bring me back any souvenirs?\"",
      },
      guardtalk_before = {
         "\"Gehennom on 5 zorkmids a day -- more like 500 a day if you ask me.\"",
         "\"Do you know where I could find some nice postcards of The Gnomish Mines?\"",
         "\"Have you tried the weird toilets?\"",
         "\"Don't stay at the Inn, I hear the food is terrible and it has rats.\"",
         "\"They told me that this was the off season!\"",
      },
      hasamulet = {
         synopsis = "[You have the Amulet.  Take it to the Astral Plane to finish your task.]",
         output = "text",
         text = [["Stand back and let me look at you, %p.
Now that you have recovered the Amulet of Yendor, I'm afraid living
out your days in %H would seem pretty tame.

"You have come too far to stop now, for there are still more tasks that
our oral history foretells for you.  Forever more, though, your name shall
be spoken by the %gP with awe.  You are truly an inspiration to your
%sp!"]],
      },
      killed_nemesis = {
         synopsis = "[%nC curses at you as %nh dies.]",
         output = "text",
         text = [[You turn in the direction of %n.  As his earthly body begins
to vanish before your eyes, you hear him curse:

    "You shall never be rid of me, %p!
    I will find you where ever you go and regain what is rightly mine."]],
      },
      leader_first = {
         synopsis = "[Someone must defeat %n.  Are your ready?]",
         output = "text",
         text = [["Is it really you, %p!  I had given up hope for your return.
As you can %x, we are desperately in need of your talents.  Someone must
defeat %n if our town is to become what it once was.

"Let me see if you are ready to be that someone."]],
      },
      leader_last = {
         synopsis = "[Leave %H and never return.]",
         output = "text",
         text = [["It is too late, %p.  You are not even worthy to die amongst us.
Leave %H and never return."]],
      },
      leader_next = {
         text = "\"Things are getting worse, %p.  I hope that this time you are ready.\"",
      },
      leader_other = {
         text = "\"I hope that for the sake of %H you have prepared yourself this time.\"",
      },
      locate_first = {
         synopsis = "[You %x the handiwork of %ns henchlings.]",
         output = "text",
         text = [[Only your faith in %d keeps you from trembling.  You %x
the handiwork of %ns henchlings everywhere.]],
      },
      locate_next = {
         text = "You know that this time you must find and destroy %n.",
      },
      nemesis_first = {
         synopsis = "[%rA will not defeat me.]",
         output = "text",
         text = [["So, %p, %l thinks that you can wrest
%o from me!

"It only proves how desperate he has become that he sends %ra to
try to defeat me.  When this day is over, I will have you enslaved
in the mines where you will rue the day that you ever entered
%i."]],
      },
      nemesis_next = {
         text = [["I let you live the last time because it gave me pleasure.
This time I will destroy you, %p."]],
      },
      nemesis_other = {
         synopsis = "[Run away or you will suffer severely.]",
         output = "text",
         text = [["These meetings come to bore me.  You disturb my workings with
%o.

"If you do not run away now, I will inflict so much suffering on you that
%l will feel guilty for ever having sent his %S to me!"]],
      },
      nemesis_wantsit = {
         synopsis = "[\"Return %o to me and we will rule %H.\"]",
         output = "text",
         text = [["You fool.  You do not know how to call upon the powers of
%o.

"Return it to me and I will teach you how to use it, and together we
will rule %H.  But do so now, as my patience grows thin."]],
      },
      nexttime = {
         text = "Once again, you are back at %H.",
      },
      offeredit = {
         synopsis = "[Take %o and with %ds guidance, recover the Amulet.]",
         output = "text",
         text = [[As %l detects the presence of %o,
he almost smiles for the first time in many a full moon.

As he looks up from %o he says:

    "You have recovered %o.  You are its
    owner now, but not its master.  Let it work with you as you continue
    your journey.  With its help, and %d to guide you on the
    %a path, you may yet recover the Amulet of Yendor."]],
      },
      offeredit2 = {
         synopsis = "[Keep %o and return to %Z through the portal.]",
         output = "text",
         text = [["%oC is yours now.  %Z
await your return through the magic portal that brought you here."]],
      },
      othertime = {
         text = [[You are back at %H.
Things appear to have become so bad that you fear that soon
%H will not be here to return to.]],
      },
      posthanks = {
         text = [["I could not be more proud than if you were my own %S, %p!
Tell me of your adventures in quest of the Amulet of Yendor."]],
      },
   },
   Val = {
      assignquest = {
         synopsis = "[Find %i; defeat %n; return with %o.]",
         output = "text",
         text = [["It is not clear, %p, for my sight is limited without our relic.
But it is now likely that you can defeat %n, and recover
%o.

"A short time ago, %n and his minions attacked this place.  They
opened the huge volcanic vents you %x about the hill, and attacked.  I knew
that this was to come to pass, and had asked %d for a group of %gP
to help defend this place.  The few you %x here are the mightiest of
Valhalla's own, and are all that are left of one hundred %d sent.

"Despite the great and glorious battle we fought, %n managed at
last to steal %o.  This has upset the balance of the universe,
and unless %oh is returned into my care, %n may start Ragnarok.

"You must find the entrance to %i.  Travel downward
from there and you will find %ns lair.  Defeat him and
return %o to me."]],
      },
      badalign = {
         synopsis = "[You have strayed from the %a path.  Return after you purify yourself.]",
         output = "text",
         text = [["NO!  This is terrible.  I see you becoming an ally of %n, and
leading his armies in the final great battles.  This must not come to
pass!  You have strayed from the %a path.  You must purge yourself,
and return here only when you have regained a state of purity."]],
      },
      badlevel = {
         synopsis = "[Come back when you are %Ra.]",
         output = "text",
         text = [["I see you and %n fighting, %p.  But you are not prepared and
shall die at %ns hand if you proceed.  No.  This will not do.
Go back out into the world, and grow more experienced at the ways of war.
Only when you have returned %Ra will you be able to defeat %n."]],
      },
      discourage = {
         "\"I am your death, %c.\"",
         "\"You cannot prevail, %r.  I have foreseen your every move.\"",
         "\"With you out of the way, Valhalla will be mine for the taking.\"",
         "\"I killed scores of %ds best when I took %o. Do you really think that one %c can stand against me?\"",
         "\"Who bears the souls of %cP to Valhalla, %r?\"",
         "\"No, %d cannot help you here.\"",
         "\"Some instrument of %d you are, %p.  You are a weakling!\"",
         "\"Never have I seen %ca so clumsy in battle.\"",
         "\"You die now, little %s.\"",
         "\"Your body I destroy now, your soul when my hordes overrun Valhalla!\"",
      },
      encourage = {
         "\"Go with the blessings of %d.\"",
         "\"Call upon %d when you are in need.\"",
         "\"Use %o if you can.  It will protect you.\"",
         "\"Magical cold is very effective against %n.\"",
         "\"To face %n, you will need to be immune to fire.\"",
         "\"May %d strengthen your sword-arm.\"",
         "\"Trust in %d.  He will not desert you.\"",
         "\"It becomes more likely that Ragnarok will come with every passing moment. You must hurry, %p.\"",
         "\"If %n can master %o, he will be powerful enough to face %d far earlier than is fated.  This must not be!\"",
         "\"Remember your training, %p.  You can succeed.\"",
      },
      firsttime = {
         synopsis = "[You arrive below %H.  Something is wrong; there is lava present.]",
         output = "text",
         text = [[You materialize at the base of a snowy hill.  Atop the hill sits
a place you know well, %H.  You immediately realize
that something here is very wrong!

In places, the snow and ice have been melted into steaming pools of
water.  Fumaroles and pools of bubbling lava surround the hill.
The stench of sulphur is carried through the air, and you %x creatures
that should not be able to live in this environment moving towards you.]],
      },
      goal_first = {
         synopsis = "[This is the lair of %n.]",
         output = "text",
         text = [[Through clouds of sulphurous gasses, you %x a rock palisade
surrounded with a moat of bubbling lava.  You remember the description
from something that %l said.  This is the lair of %n.]],
      },
      goal_next = {
         text = "Once again, you stand in sight of %ns lair.",
      },
      gotit = {
         synopsis = "[You must return %o to %l.]",
         output = "text",
         text = [[As you pick up %o, your mind is suddenly filled with images,
and you perceive all of the possibilities of each potential choice you
could make.  As you begin to control and channel your thoughts, you
realize that you must return %o to %l immediately.]],
      },
      guardtalk_after = {
         "\"Hail, and well met, brave %c.\"",
         "\"May %d guide your steps, %p.\"",
         "\"%lC told us you had succeeded!\"",
         "\"You recovered %o just in time, %p.\"",
         "\"Hail %d, for delivering %o back to us.\"",
      },
      guardtalk_before = {
         "\"Hail, and well met, brave %c.\"",
         "\"May %d guide your steps, %p.\"",
         "\"%lC weakens.  Without %o, her foresight is dim.\"",
         "\"You must hurry, %p, else Ragnarok may well come.\"",
         "\"I would deal with this foul %n myself, but %d forbids it.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to %ds temple on the Astral Plane and offer it.]",
         output = "text",
         text = [["Excellent, %p.  I see you have recovered the Amulet!

"You must take the Amulet to the Great Temple of %d, on the Astral
Plane.  There you must offer the Amulet to %d.

"Go now, my %S.  I cannot tell you your fate, as the power of the
Amulet interferes with mine.  I hope for your success."]],
      },
      killed_nemesis = {
         synopsis = "[%nC dies.]",
         output = "text",
         text = [[A look of surprise and horror appears on %ns face.

    "No!!!  %o has lied to me!  I have been misled!"

Suddenly, %n grasps his head and screams in agony, then dies.]],
      },
      leader_first = {
         synopsis = "[We need your aid.  Are you ready?]",
         output = "text",
         text = [["Ah, %p, my %S.  You have returned to %H
at last.  We are in dire need of your aid, but I must determine if you
are yet ready for such an undertaking.

"Let me read your fate..."]],
      },
      leader_last = {
         synopsis = "[\"Begone from my presence and never return.\"]",
         output = "text",
         text = [["No, %p.  Your fate is sealed.  I must cast about for another
champion.  Begone from my presence, and never return.  Know this, that
you shall never succeed in this life, and Valhalla is denied to you."]],
      },
      leader_next = {
         text = [["Let me read the future for you now, %p, perhaps you have managed to
change it enough..."]],
      },
      leader_other = {
         text = [["Again, I shall read your fate, my %S.  Let us both hope that you have
made changes to become ready for this task..."]],
      },
      locate_first = {
         synopsis = "[This is the entrance to %i.]",
         output = "text",
         text = [[The ice and snow gives way to a valley floor.  You %x ahead of you
a huge round hill surrounded by pools of lava.  This then is the entrance
to %i.  It looks like you're not going to get in without
a fight though.]],
      },
      locate_next = {
         text = "Once again, you stand before the entrance to %i.",
      },
      nemesis_first = {
         synopsis = "[\"%oC has shown me that I must kill you.\"]",
         output = "text",
         text = [["So!  %lC has finally sent %ca to challenge me!

"I thought that mastering %o would enable me to challenge
%d, but it has shown me that first I must kill you!  So come, little
%s.  Once I defeat you, I can at last begin the final battle with %d."]],
      },
      nemesis_next = {
         text = "\"Again you challenge me, %r.  Good.  I will kill you now.\"",
      },
      nemesis_other = {
         text = "\"Have you not learned yet?  You cannot defeat %n!\"",
      },
      nemesis_wantsit = {
         text = "\"I will kill you, %c, and wrest %o from your mangled hands.\"",
      },
      nexttime = {
         text = "Once again, you are near the abode of %l.",
      },
      offeredit = {
         synopsis = "[Take %o.  Search for the Amulet.]",
         output = "text",
         text = [[As you approach, %l rises and touches %o.

"You may take %o with you, %p.  I have removed from
it the power to foretell the future, for that power no mortal should
have.  Its other abilities, however, you have at your disposal.

"You must now begin in %ds name to search for the Amulet of Yendor.
May your steps be guided by %d, my %S."]],
      },
      offeredit2 = {
         synopsis = "[You are %os keeper now.  Return through the portal and find the Amulet.]",
         output = "text",
         text = [["Careful, %p!  %oC might break, and that would be
a tragic loss.  You are its keeper now, and the time has come to
resume your search for the Amulet.  %Z await your
return through the magic portal that brought you here."]],
      },
      othertime = {
         text = [[Again you materialize near %ls abode.  You have a nagging feeling
that this may be the last time you come here.]],
      },
      posthanks = {
         text = [["Greetings, %p.  I have not been able to pay as much attention to
your search for the Amulet as I have wished.  How do you fare?"]],
      },
   },
   Wiz = {
      assignquest = {
         synopsis = "[Travel to %i; overcome %n; return with %o.]",
         output = "text",
         text = [["Yes, %p, you truly are ready for this dire task.  Listen,
carefully, for what I tell you now will be of vital importance.

"Since you left us to hone your skills in the world, we unexpectedly came
under attack by the forces of %n.  As you know, we thought
%n had perished at the end of the last age, but, alas, this was
not the case.

"%nC sent an army of abominations against us.  Among them was a
minion, mindless and ensorcelled, and thus, in the confusion, it was
able to penetrate our defenses.  Alas, this creature has stolen
%o and I fear has delivered %oh to %n.

"Over the years, I had woven most of my power into this amulet, and thus,
without it, I have but a shadow of my former power, and I fear that I
shall soon perish.

"You must travel to %i, and within its dungeons,
find and overcome %n, and return %o to me.

"Go now, with %d, and complete this quest before it is too late."]],
      },
      badalign = {
         synopsis = "[Go; come back when you are worthy of %d.]",
         output = "text",
         text = [["You amaze me, %p!  How many times did I tell you that the way of a mage
is an exacting one.  One must use the world with care, lest one leave it
in ruins and simplify the task of %n.

"You must go back and show your worthiness.  Do not return until you are
truly ready for this quest.  May %d guide you in this task."]],
      },
      badlevel = {
         synopsis = "[Go; return when you are %Ra.]",
         output = "text",
         text = [["Alas, %p, you have not yet shown your proficiency as a worthy
spellcaster.  As %ra, you would surely be overcome in the challenge
ahead.  Go, now, expand your horizons, and return when you have attained
renown as %Ra."]],
      },
      discourage = {
         "\"Your puny powers are no match for me, fool!\"",
         "\"When you are defeated, your torment will last for a thousand years.\"",
         "\"After your downfall, %p, I shall devour %l for dessert!\"",
         "\"Are you ready yet to beg for mercy?  I could be lenient...\"",
         "\"Your soul shall join the enslaved multitude I command!\"",
         "\"Your lack of will is evident, and you shall die as a result.\"",
         "\"Your faith in %d is for naught!  Come, submit to me now!\"",
         "\"A mere %r is nothing compared to my skill!\"",
         "\"So, you are the best hope of %l?  How droll.\"",
         "\"Feel my power, %c!  My victory is imminent!\"",
      },
      encourage = {
         "\"Beware, for %n is immune to most magical attacks.\"",
         "\"To enter %i you must pass many traps.\"",
         "\"%nC may be vulnerable to physical attacks.\"",
         "\"%d will come to your aid when you call.\"",
         "\"You must utterly destroy %n.  He will pursue you otherwise.\"",
         "\"%oC is a mighty artifact.  With it you can destroy %n.\"",
         "\"Go forth with the blessings of %d.\"",
         "\"I will have my %gP watch for your return.\"",
         "\"Feel free to take any items in that chest that might aid you.\"",
         "\"You will know when %o is near.  Proceed with care!\"",
      },
      firsttime = {
         synopsis = "[You have arrived at %ls tower but something is very wrong.]",
         output = "text",
         text = [[You are suddenly in familiar surroundings.  You notice what appears to
be a large, squat stone structure nearby.  Wait!  That looks like the
tower of your former teacher, %l.

However, things are not the same as when you were last here.  Mists and
areas of unexplained darkness surround the tower.  There is movement in
the shadows.

Your teacher would never allow such unaesthetic forms to surround the
tower...  unless something were dreadfully wrong!]],
      },
      goal_alt = {
         text = "You have returned to %ns lair.",
      },
      goal_first = {
         text = "You feel your mentor's presence; perhaps %o is nearby.",
      },
      goal_next = {
         text = "The aura of %o tingles at the edge of your perception.",
      },
      gotit = {
         synopsis = "[You feel %os power and know you should return %oh to %l.]",
         output = "text",
         text = [[As you touch %o, its comforting power infuses you
with new energy.  You feel as if you can detect others' thoughts flowing
through it.  Although you yearn to wear %o and
attack the Wizard of Yendor, you know you must return it to its rightful
owner, %l.]],
      },
      guardtalk_after = {
         "\"I have some eye of newt to trade, do you have a spare blind-worm's sting?\"",
         "\"The magic portal now seems like it will remain stable for quite some time.\"",
         "\"Have you noticed how much stronger %l is since %o was recovered?\"",
         "\"Thank %d!  We weren't positive you would defeat %n.\"",
         "\"I, too, will venture into the world, because %n was but one of many evils to be vanquished.\"",
      },
      guardtalk_before = {
         "\"Would you happen to have some eye of newt in that overstuffed pack, %s?\"",
         "\"Ah, the spell to create the magic portal worked.  Outstanding!\"",
         "\"Hurry!  %lC may not survive that casting of the portal spell!\"",
         "\"The spells of %n were just too powerful for us to withstand.\"",
         "\"I, too, will venture into the world, because %n is but one of many evils to be vanquished.\"",
      },
      hasamulet = {
         synopsis = "[Take the Amulet to %ds altar on the Astral Plane.]",
         output = "text",
         text = [["Congratulations, %p.  I always knew that if anyone could succeed
in defeating the Wizard of Yendor and his minions, it would be you.

"Go now, and take the Amulet to the Astral Plane.  Once there, present
the Amulet on the altar of %d.  Along the way you shall pass through
the four Elemental Planes.  These planes are like nothing you have ever
experienced before, so be prepared!

"For this you were born, %s!  I am very proud of you."]],
      },
      killed_nemesis = {
         synopsis = "[%nC curses you as %nh dies.]",
         output = "text",
         text = [[%nC, whose body begins to shrivel up, croaks out:

    "I shall haunt your progress until the end of time.  A thousand
    curses on you and %l."

Then, the body bursts into a cloud of choking dust, and blows away.]],
      },
      leader_first = {
         synopsis = "[You have come a long way, but are you ready for the task I require?]",
         output = "text",
         text = [["Come closer, %p, for my voice falters in my old age.
Yes, I see that you have come a long way since you went out into the
world, leaving the safe confines of this tower.  However, I must first
determine if you have all of the skills required to take on the task
I require of you."]],
      },
      leader_last = {
         synopsis = "[\"Get out of here!\"]",
         output = "text",
         text = [["You fool, %p!  Why did I waste all of those years teaching you
the esoteric arts?  Get out of here!  I shall find another."]],
      },
      leader_next = {
         text = "\"Well, %p, you have returned.  Perhaps you are now ready...\"",
      },
      leader_other = {
         text = [["This is getting tedious, %p, but perseverance is a sign of a true mage.
I certainly hope that you are truly ready this time!"]],
      },
      locate_first = {
         text = "Wisps of fog swirl nearby.  You feel that %ns lair is close.",
      },
      locate_next = {
         text = "You believe that you may once again invade %i.",
      },
      nemesis_first = {
         synopsis = "[\"Your destruction should make for good sport.\"]",
         output = "text",
         text = [["Ah, I recognize you, %p.  So, %l has sent you to steal
%o from me, hmmm?  Well, %lh is a fool to send such
a mental weakling against me.

"Your destruction, however, should make for good sport.  In the end, you
shall beg me to kill you!"]],
      },
      nemesis_next = {
         synopsis = "[\"Your soul shall soon be mine to command.\"]",
         output = "text",
         text = [["How nice of you to return, %p!  I enjoyed our last meeting.  Are you
still hungry for more pain?

"Come!  Your soul, like %o, shall soon be mine to command."]],
      },
      nemesis_other = {
         text = [["I'm sure that your perseverance shall be the subject of innumerable
ballads, but you shall not be around to hear them, I fear!"]],
      },
      nemesis_wantsit = {
         text = [["Thief!  %oC belongs to me, now.  I shall feed
your living flesh to my minions."]],
      },
      nexttime = {
         text = "Once again, you are back at %H.",
      },
      offeredit = {
         synopsis = "[Take %o with you in your quest for the Amulet.]",
         output = "text",
         text = [[%lC notices %o in your possession,
beams at you and says:

    "I knew you could defeat %n and retrieve
    %o.  We shall never forget this
    brave service.

    "Take %oh with you in your quest for the Amulet of Yendor.
    I can sense that it has attuned %oiself to you already.

    "May %d guide you in your quest, and keep you from harm."]],
      },
      offeredit2 = {
         synopsis = "[Keep %o, return through the portal to %Z; find the other Amulet.]",
         output = "text",
         text = [["You are the keeper of %o now.  It is time to
recover the /other/ Amulet.  %Z await your return through
the magic portal which brought you here."]],
      },
      othertime = {
         text = [[You are back at %H.
You have an odd feeling this may be the last time you ever come here.]],
      },
      posthanks = {
         text = [["Come near, my %S, and share your adventures with me.
So, have you succeeded in your quest for the Amulet of Yendor?"]],
      },
   },
}
