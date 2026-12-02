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
         "“悔改吧，汝便可得救！”",
         "“汝将为汝的傲慢付出代价！”",
         "“很快，我的孩子，汝就要去见汝的造物主了。”",
         "“伟大的%D派我来让你为你的罪孽付出代价！”",
         "“%D的愤怒如今降临于你！”",
         "“汝的性命如今归%D所有！”",
         "“汝想领受最后的祝福吗？”",
         "“汝不过是一片无神的虚空。”",
         "“汝不配寻求护身符。”",
         "“没有人料得到西班牙宗教裁判所！”",
         "“审判已降于汝身，%p。”",
         "“汝的清算之日已近，%p。”",
         "“汝将被带到%D面前，为汝的罪行受审！”",
         "“以%D为证，我将把汝击倒。”",
      },
      banished = {
         synopsis = "[你背叛了对%d的忠诚，被逐出%H。]",
         output = "text",
         text = [[“你背叛了所有效忠于%d的人，而你自己也曾是其中之一。我对%d的忠诚坚
定不移，我无法宽恕，也无法接受你的所作所为。

离开这里。你永远不得再踏入%H一步。你所追寻之物已永远失落，因为没有
开启之铃，你将永远无法进入那持有护身符者所居之处。

走吧！你已被逐出此地。]],
      },
      demon_cuss = {
         "“我一看汝那颗石头脑袋，还误以为汝是一座雕像呢。”",
         "“常来这里吗？”",
         "“痛楚会让汝兴奋吗？要不要改用鞭子？”",
         "“我把汝的肺扯出来时，汝以为会觉得痒吗？”",
         "“吃黏液去死吧！”",
         "“去吧，去找汝的妈妈来！我等着。”",
         "“去跟一群独角兽玩跳山羊吧！”",
         "“汝是喝醉了，还是向来都这么笨手笨脚？”",
         "“这次就打汝一顿屁股放过汝，下不为例。”",
         "“我见过比汝更聪明（也更好看）的酸液团。”",
         "“看！汝的鞋带松了！”",
         "“饶了我吧！汝想让我笑死吗？”",
         "“快逃啊！活下来改天再逃！”",
         "“汝打架最好比汝穿衣服强一点！”",
         "“汝和汝的表亲之间，美杜莎还比较漂亮。”",
         "“我看汝刚才对那边那具尸体动了不自然的心思吧，嗯，无赖？”",
         "“拿根橡皮管塞进汝的鼻孔吧！”",
         "“说真的，汝的尸体也不会比现在更臭了！”",
         "“等等！我变成网格虫，给汝一点胜算！”",
         "“何必找护身符？汝只会把它弄丢，蠢货。”",
         "“汝应该去当喜剧演员，汝的本事实在太可笑了！”",
         "“汝的眼神如此空洞，我还以为汝是浮眼！”",
         "“汝的脑袋连夺心魔都不屑一啃！”",
         "“只有汝的倒影才会爱汝！”",
         "“汝有没有想过遮一遮汝的体臭？”",
         "“且慢！汝这张脸真是最精致的酷刑！”",
         "“我本想朝汝放个屁，但那恐怕反而会改善汝的气味！”",
      },
      legacy = {
         synopsis = "[%dC选中了你，要你为%dI夺回彦多护身符。]",
         output = "menu",
         text = [[%d之书上如此记载：

    创世之后，残暴之神摩洛反抗造物主马尔杜克的权威。
    摩洛从马尔杜克手中盗走了众神神器中最强大的一件
    ——彦多护身符，并将它藏在冥界葛汗诺姆的幽暗洞穴中；
    如今他潜伏于彼，等待时机。

你的%G%d想要得到护身符，借此在众神之中取得应有的至高地位。

你，一名刚受完训练的%r，自出生起便被预言为%d的工具。你注定要为你的
神祇夺回护身符，或在尝试中死去。你的命运之时已经到来。为了我们所有
人：勇敢地与%d同行吧！]],
      },
-- starting with 'pauper' option set, last paragraph differs from normal legacy
      pauper_legacy = {
         synopsis = "[%dC选中了你，要你为%dI夺回彦多护身符。]",
         output = "menu",
         text = [[%d之书上如此记载：

    创世之后，残暴之神摩洛反抗造物主马尔杜克的权威。
    摩洛从马尔杜克手中盗走了众神神器中最强大的一件
    ——彦多护身符，并将它藏在冥界葛汗诺姆的幽暗洞穴中；
    如今他潜伏于彼，等待时机。

你的%G%d想要得到护身符，借此在众神之中取得应有的至高地位。

你，一名未受训练的%r，一直未能做好成为%d之工具的充分准备。尽管如此，
你仍注定要为你的神祇夺回护身符，或在尝试中死去。你的命运之时已经到
来。为了我们所有人：勇敢地与%d同行吧！]],
      },
      quest_complete_no_bell = {
         text = [[“被%n囤藏的那只银铃，对于找到彦多护身符将不可或缺。”]],
      },
      quest_portal = {
         output = "pline",
         text = [[你收到一则来自%l的微弱心灵感应讯息：
%H急需你的帮助！
去找一个……的传送装置。
你没能听清最后那段讯息。]],
      },
      quest_portal_again = {
         text = "你再次感觉到%l在恳求帮助。",
      },
      quest_portal_demand = {
         text = "你再次感觉到%l在要求你前往。",
      },
   },
   Arc = {
      assignquest = {
         synopsis = "[%nC偷走了%o。找到%i，打倒%ni，并带回%O。]",
         output = "text",
         text = [[“学院正逢危难之时，因为%na偷走了%o。没有了它，大学董事会很快就不得
不撤销我们的研究经费。

“你必须找到%i的入口。你会在里面找到%n。

“然后你必须打倒%n，把%o带回来给我。

“唯有如此，我们才能阻止可能让这所学院关门的预算削减。

“愿%d的智慧指引你。”]],
      },
      badalign = {
         synopsis = "[“%pC，你已偏离了%a之道。净化你自己吧！”]",
         output = "text",
         text = [[“%pC！我听说你一直在用马虎的手法。你最近的成果实在称不上是%ra该有
的水准！

“你怎么会偏离%a之道呢？离开这里，等你净化了自己再回来。”]],
      },
      badlevel = {
         synopsis = "[%pC，区区一个%r经验太浅了。]",
         output = "text",
         text = [[“%p，你的经验还太浅，无法承担如此艰巨的任务。区区一个%r不可能经受
得住所需的严酷考验而活下来。去吧，等你的冒险让你学到更多之后再来。”]],
      },
      discourage = {
         "“尽管放手一搏吧，%p。你打不倒我的。”",
         "“我要趁你还有气息时，把你的血肉从身上撕下来！”",
         "“先是你，%p，然后我要毁掉你的导师%l。”",
         "“累了吗，%p？我的力量来自我的主人，绝不会衰竭！”",
         "“我要把汝的灵魂从汝的躯体中扯出来吞噬掉！”",
         "“你太过%a了——这使你软弱。你将死在这里。”",
         "“%d已经抛弃你了！你完了！”",
         "“区区一个%r休想打倒我！”",
         "“如果你就是%l能派来的最强者，那我没什么好怕的。”",
         "“去死吧，%c！我要把你的尸骸当作战利品展示。”",
      },
      encourage = {
         "“小心，%n既强大又狡猾。”",
         "“要找到%i的入口，你必须通过许多陷阱。”",
         "“%nt也许经不起魔法寒冷的攻击。”",
         "“当你遇上%n时，向%d祈求吧。”",
         "“你必须消灭%n。否则它会一直追杀你。”",
         "“%oC是强大的护符。有了它，你就能消灭%n。”",
         "“带着%d的祝福出发吧。”",
         "“我会让我的%gP留意你的归来。”",
         "“记住，不要偏离真正的%a之道。”",
         "“当你接近时，或许能感应到%o。”",
      },
      firsttime = {
         synopsis = "[你抵达了%H，但情况不太对劲。]",
         output = "text",
         text = [[你突然置身于熟悉的环境中。远处的建筑似乎是你的母校，但有些不对劲。
感觉就像最近发生过暴动，或是%H遭到了围攻。

所有的窗户都被木板封住，入口周围散落着各种物品。

远处似乎有奇怪而令人生畏的身影在移动。]],
      },
      goal_alt = {
         text = "你回到了%ns巢穴。",
      },
      goal_first = {
         synopsis = "[这种奇怪的感觉必定是%o的存在。]",
         output = "text",
         text = [[一股奇怪的感觉涌上心头，你回想起在%l的多场讲课中学到的种种。

你意识到，这种感觉必定是%o的存在。]],
      },
      goal_next = {
         text = "%o那熟悉的存在感弥漫在空气中。",
      },
      gotit = {
         synopsis = "[%o的力量流遍你的全身！你必须把它交还给%l。]",
         output = "text",
         text = [[%o的力量流遍你的全身！你觉得自己现在就算对上彦多巫师本人也能获胜，
但你知道你必须把%o交还给%l。]],
      },
      guardtalk_after = {
         "“前几天晚上你有看拉什·拉鲁演的《老怀俄明之歌》吗？”",
         "“嘿，老兄，有幻觉药水要卖吗？”",
         "“我看你这下肯定能升上正教授了。”",
         "“所以，%n和你的入学考试，哪个比较惨？”",
         "“%oC是很了不起，但比不上我挖出来的那些骨头！”",
      },
      guardtalk_before = {
         "“前几天晚上你有看拉什·拉鲁演的《老怀俄明之歌》吗？”",
         "“嘿，老兄，有幻觉药水要卖吗？”",
         "“你有看到%l上次发掘带回来的那件古物吗？”",
         "“那*你*觉得我们是从哪个物种演化来的？”",
         "“原来你就是%ls得意门生！真不知道他看上你哪一点。”",
      },
      hasamulet = {
         synopsis = "[把护身符带到星界，在%d的祭坛上献上它。]",
         output = "text",
         text = [[“恭喜你，%p。我还在想是否有人能胜过那巫师和摩洛的爪牙。现在，你必
须踏上最后一次冒险。

“带上护身符，设法前往星界。你必须在那里找到%d的祭坛，并在祭坛上献
上护身符，以完成你的使命。

“记住，你现在的路应该始终向上。”]],
      },
      killed_nemesis = {
         text = "%n的躯体在一团有毒的烟雾中消散了。",
      },
      leader_first = {
         synopsis = "[“你回来了，%p，来面对一项艰难的任务。”]",
         output = "text",
         text = [[“你终于回来了，%p。你一直是我最有前途的学生。让我看看你是否已准备
好迎接你职业生涯中最艰难的任务。”]],
      },
      leader_last = {
         synopsis = "[“%pC，你辜负了我们。滚吧！”]",
         output = "text",
         text = [[“%p，你辜负了我们。我所有细心的栽培都白费了。滚吧！你在这所学院的
终身职已被撤销！

“你是这个行业的耻辱！”]],
      },
      leader_next = {
         text = [[“%p，你又站在我面前了。
让我看看你这段期间是否积累了经验。”]],
      },
      leader_other = {
         text = [[“%p，你又一次从野外回来了。
你终于准备好去完成那项必须完成的任务了吗？”]],
      },
      locate_first = {
         synopsis = "[这座阴森的建筑里必定藏着%i的入口。]",
         output = "text",
         text = [[一片平原在你面前展开。平原的另一头矗立着一座阴森的建筑。

你有种感觉，你很快就会找到%i的入口。]],
      },
      locate_next = {
         text = "你又一次来到%i的入口附近。",
      },
      nemesis_first = {
         synopsis = "[“来吧，%p，我要毁灭你！”]",
         output = "text",
         text = [[“所以，%p，你以为你能成功夺回%o，就在你的老师%l已经失败之后？

“来吧，尽你所能！我会毁灭你，再啃你的骨头。”]],
      },
      nemesis_next = {
         synopsis = "[“你又想胜过我了吗，%p？你永远夺不回%o。”]",
         output = "text",
         text = [[“你又想胜过我了，是吗，%p？好吧，你会再失败一次。

“你永远夺不回%o。

“我要把你的灵魂带到本源界，供我的主人取乐。”]],
      },
      nemesis_other = {
         text = "“你还不死心，%p！很好。现在，你就去死吧！”",
      },
      nemesis_wantsit = {
         text = [[“我要从你手中夺走%o，%p，然后再大啖你的内脏！”]],
      },
      nexttime = {
         text = "你又一次回到了%H。",
      },
      offeredit = {
         synopsis = "[%lC吩咐你从今以后守护%o。]",
         output = "text",
         text = [[%lC轻触了%o一下，凝视着它，然后对你微笑道：

“做得好，%p。你打倒了%n，夺回了%o。但我担心它在这里永远不会安全。

请带着%o一起走吧。你，%p，现在比我更能守护它。

愿%d的祝福伴随你、守护你。”]],
      },
      offeredit2 = {
         synopsis = "[“穿过魔法传送门，前往%Z，继续寻找护身符吧。”]",
         output = "text",
         text = [[“小心，%p！%oC可能会碎掉，那将是悲惨的损失。你现在是它的守护者了，
是时候继续寻找护身符了。%Z正等着你穿过带你来此的魔法传送门归去。”]],
      },
      othertime = {
         text = [[你回到了%H。
你有种奇怪的感觉，这也许是你最后一次来这里了。]],
      },
      posthanks = {
         synopsis = "[“你为%d夺回彦多护身符的任务有进展了吗？”]",
         output = "text",
         text = [[“欢迎回来，%p。你为%d夺回彦多护身符的任务有进展了吗？”]],
      },
   },
   Bar = {
      assignquest = {
         synopsis = "[“找到%n，打倒%ni，把%o带回来给我们。”]",
         output = "text",
         text = [[“世界极需你的帮助，%p。

“大约六个月前，我得知一名人称%n的神秘术士，开始在%ni身边聚集一大群
亡命之徒与强盗。

“差不多同一时间，你曾与之并肩驰骋的这些人，从一支图兰商队手中‘解放’
了一件强大的魔法护符——%o。

“%nC和%nj黑色大军席卷了%i，击败了那里的人，把他们赶进了沙漠。他夺
走了%o，企图让它屈从于%nj意志。我察觉到命运之流的微妙变化，便加入
了这些人。然后我发出了召唤你的讯息。

“如果%n能让%o屈从于%nj意志，他将变得几乎无法被摧毁。届时他便能奴役
全世界人们的心智。你是唯一的希望。众神眷顾着你，有%d在你身后，唯有
你能打倒%n。

“你必须前往%i。从那里，你可以追踪到%n，打倒%ni，把%o带回来给我们。
唯有如此，世界才能安全。”]],
      },
      badalign = {
         synopsis = "[“你已偏离了%a之道。等你赎罪之后再回来。”]",
         output = "text",
         text = [[“%pC！你已偏离了%a之道！如果你在这种状态下试图战胜%n，他必定会奴役
你的灵魂。你唯一的希望，也是我们唯一的希望，就在于你的净化。去吧，
等你觉得准备好了再回来。”]],
      },
      badlevel = {
         synopsis = "[“你的经验太浅。等你成为%Ra之后再回来。”]",
         output = "text",
         text = [[“%p，恐怕你的经验还太浅，无法面对%n。唯有在%d帮助下的%Ra，才有望打
倒%ni。”]],
      },
      discourage = {
         "“今晚我的宠物们会拿你的尸骸当晚餐！”",
         "“你这种%ra真是丢人现眼。”",
         "“趁还来得及快逃吧，%c。我的下一道咒语就是你的最后一刻。”",
         "“我要用你的皮来装订我的下一本魔法书。”",
         "“%d现在保护不了你了。你就死在这里吧。”",
         "“你那%a的本性使你软弱。你打不倒我的。”",
         "“来吧，%c。我杀了你之后，就让大军去对付你的部落。”",
         "“等你一死，我的大军就会收拾掉%l和你的部落。”",
         "“战斗吧，%c，还是你害怕强大的%n？”",
         "“你失败了，%c。现在，我的胜利已然完成。”",
      },
      encourage = {
         "“%nC精通黑暗之术，但并非刀枪不入。”",
         "“记住，%n是一名伟大的术士。他生活在亚特兰蒂斯的时代。”",
         "“如果你失败了，%p，我将无法长久保护这些人。”",
         "“要进入%i，你必须非常隐秘。大军会严加戒备。”",
         "“在你需要的时候，向%d祈求吧。”",
         "“愿%d保护你，指引你的脚步。”",
         "“如果你能拿到%o，就带在身上祈求好运吧。”",
         "“我无法抵挡%ns巫术。但%d会帮助你。”",
         "“别怕%n。我知道你能打倒%ni。”",
         "“你前方还有一条伟大的道路要走，%p，但得先打倒%n才行。”",
      },
      firsttime = {
         synopsis = "[你来到%H附近，但感觉到附近有邪恶的魔法。]",
         output = "text",
         text = [[你谨慎地审视四周，全身感官都警觉着任何可能的危险迹象。在远处，你可
以%x%H那熟悉的轮廓。

但你心想，%l为什么会在那里呢？

突然，你感觉到空气中弥漫着邪恶魔法的气息，颈后的汗毛全都竖了起来。

你不假思索地备好武器，低声咕哝道：

    “以%d之名，今天必将血流成河。”]],
      },
      goal_first = {
         synopsis = "[这里必定就是%n的巢穴。]",
         output = "text",
         text = [[你感觉到周围的空气中充斥着一股能量，颈后的汗毛竖了起来。你压下想让
你转身逃跑的原始恐慌。这里必定就是%n的巢穴。]],
      },
      goal_next = {
         text = "你再次感觉到周围的空气中弥漫着沉重而恶毒的魔法能量。",
      },
      gotit = {
         synopsis = "[你感觉到%o的力量流过你的双手。]",
         output = "text",
         text = [[当你拿起%o时，你感觉到它的力量流过你的双手。即使你正握着它，它似乎
同时存在于两个以上的地方。]],
      },
      guardtalk_after = {
         "“这里的仗打得真痛快——敌人的血浸透了土地！”",
         "“记住，荣耀就是把敌人踩在脚下！”",
         "“大军已被击溃，好日子又要回来了。”",
         "“你打倒了%n，为我们的氏族带来了莫大的荣耀。”",
         "“你将会是%l的合格继承人。”",
      },
      guardtalk_before = {
         "“这里的仗打得真痛快——敌人的血浸透了土地！”",
         "“记住，荣耀就是把敌人踩在脚下！”",
         "“自从大军来了以后，就没什么财宝可抢了。”",
         "“大军人多势众，但没什么胆量。”",
         "“%lC是个怪人，但他帮忙保护了我们。”",
      },
      hasamulet = {
         synopsis = "[“把护身符带到星界%d的祭坛上献上它。”]",
         output = "text",
         text = [[“这真是太奇妙了，%p。我原本担心你不可能完成你的任务，但你竟然拥有
了彦多护身符！

“自你离开后，我一直不断研读贤者们的典籍。在《斯凯洛斯之书》中，我
找到了这段话：

    %d将使一名孩子降生于世。这孩子将经由战斗与魔法的试炼
    而变得强大，因为这是%d的旨意。据说%d之子将夺回
    在太初之时从造物主那里被盗走的彦多护身符。

“既然你现在拥有了护身符，%p，我猜那本书说的就是你。

    %d之子将带着护身符前往星界，那里有%d的大神殿。
    护身符将在那里%dJ祭坛上献给%d。届时这孩子将永远
    以所有%cP的勇士身份侍立于%d身旁。

“我所知道的就这些了，%p。希望对你有帮助。”]],
      },
      killed_nemesis = {
         synopsis = "[%nC诅咒了你，但你感觉到那股压倒性的魔法气息正在消退。]",
         output = "text",
         text = [[%nC倒在地上，对你发出最后的诅咒。接着%nj躯体慢慢淡去，仿佛消散在你
周围的空气中。你渐渐意识到，空气中那股压倒性的魔法气息已开始消退。]],
      },
      leader_first = {
         synopsis = "[“你终于回来了。有一项伟大的任务等着你去承担。”]",
         output = "text",
         text = [[“啊，%p。你终于回来了。世界正迫切需要你的帮助。有一项伟大的任务等
着你去承担。

“但首先，我必须看看你是否已准备好迎接这样的挑战。”]],
      },
      leader_last = {
         synopsis = "[“你背叛了%d；%n很快就会毁灭我们。滚吧！”]",
         output = "text",
         text = [[“呸！你背叛了众神，%p。你永远得不到你所渴望的荣耀。你未能遵循真正
的道路，已经断送了这样的未来。

“我会尽我所能保护这些人，但%n很快就会击败我，并毁灭所有曾称你为%s
的人。现在，滚吧！”]],
      },
      leader_next = {
         text = "“%p，你回来了。现在准备好接受挑战了吗？”",
      },
      leader_other = {
         text = "“你又站在我面前了，%p。想必你已做好准备。”",
      },
      locate_first = {
         synopsis = "[你找到了%i。]",
         output = "text",
         text = [[沙漠的微风中飘来了水的气息。你知道你已经找到了%i。]],
      },
      locate_next = {
         text = "你又一次有机会潜入%i。",
      },
      nemesis_first = {
         synopsis = "[%nC夸耀%nh杀过许多人。“准备受死吧，%c。”]",
         output = "text",
         text = [[“所以，这就是那个二流术士%l派来替%lj办事的家伙。在你之前我已杀过许
多人。你可没法让我玩得尽兴。

“准备受死吧，%c。”]],
      },
      nemesis_next = {
         text = "“我已在你身上浪费太多时间了。现在，你就去死吧。”",
      },
      nemesis_other = {
         text = "“你又回来了，%c！现在准备好赴死了吗？”",
      },
      nemesis_wantsit = {
         text = [[“我要把%o夺回来，你这可悲的冒牌%ca。还有你的命也一样。”]],
      },
      nexttime = {
         text = [[你又一次接近了%H。你知道%l会在那里等着。]],
      },
      offeredit = {
         synopsis = "[%lC要你守护%o，并在你凯旋时回来。]",
         output = "text",
         text = [[当%l看见%o时，他露出微笑说道：

    做得好，%p。你把世界从必然的毁灭中拯救了出来。
    那么现在，%o该如何处置呢？

    这些人虽然勇敢，却无望守住它，抵挡其他术士——
    他们必定会像%n一样察觉到它。

    带着%o走吧，%p。它会在你的冒险中守护你，
    而你也最能守护它。你即将踏上的旅程，远比你所知的
    更加伟大。

    记住我，%p，等你凯旋之后再回来。届时我会告诉你
    你必须做什么。时候到了，你自然会明白。]],
      },
      offeredit2 = {
         synopsis = "[“你保管%o吧。回到%Z去寻找护身符。”]",
         output = "text",
         text = [[%l虔敬地凝视着%o，然后又看向你。

“你现在是它的守护者了，是时候继续寻找护身符了。%Z正等着你穿过带你
来此的魔法传送门归去。”]],
      },
      othertime = {
         text = [[你再次走近%H，你心想这也许是最后一次了。]],
      },
      posthanks = {
         text = "“告诉我们，%p，你的伟大任务进行得顺利吗？”",
      },
   },
   Cav = {
      assignquest = {
         synopsis = "[找到并打倒%n，夺回%o，带着它回来。]",
         output = "text",
         text = [[“你现在确实准备好了，%p。我要告诉你一个关于你的族人深受苦难的故事：

“你出发去进行灵境追寻后不久，洞穴就遭到了%n派来对付我们的怪物入侵。

“她自己因为体型庞大而无法攻击我们，但她的爪牙从那时起就不断骚扰我
们。在最初的几次攻击中，许多人丧命，而%n的爪牙设法偷走了%o。他们把
它带到了%i，而我们的%g战士没有一个能去得了那里。

“你必须找到%i，并在那里从%n手中夺回%o。她守护它就像守护她得到的所
有宝藏一样小心翼翼。但只要有了它，我们就能让洞穴再次安全。

“拜托了，%p，为我们夺回%o，把它带回这里来。”]],
      },
      badalign = {
         synopsis = "[“你已不再遵循%a之道。去吧，净化你自己。”]",
         output = "text",
         text = [[“%pC！你已背离了我的教诲。你不再如你应当的那样遵循%a之道。我将你逐
出这些洞穴，去吧，净化你自己。然后，你或许就能完成这项任务。”]],
      },
      badlevel = {
         synopsis = "[“%rA的经验太浅了。等你有所长进再回来。”]",
         output = "text",
         text = [[“唉，%p，你的经验还太浅，无法踏上我打算交给你的这种艰难任务。

“%rA根本不可能撑过找到%i所需的严酷考验，更别说去面对%n本人了。

“再多冒险一些，你就会学到你所需要的技能。这是%d的旨意。”]],
      },
      discourage = {
         "“你太弱了，%c。对万龙之母来说根本不算挑战。”",
         "“我饿了，%r。你看起来像是道不错的开胃菜！”",
         "“要跟我共进午餐吗？你就是主菜，%c。”",
         "“有了%o，我天下无敌！你不可能成功的。”",
         "“你的导师%l已经失败了。你根本不足为惧。”",
         "“你会死在这里，%c。%rA休想打倒我。”",
         "“你，区区一个%r，竟敢挑战%n的力量？哈！”",
         "“我是万龙之母！你休想打倒我。”",
         "“我的爪子现在很锋利。我要把你撕成碎片！”",
         "“%d已经抛弃你了，%c。这里是我的领域。”",
      },
      encourage = {
         "“%nC对她自己的吐息武器免疫。你应该对她使用她自己不会用的魔法。”",
         "“当你遇上%n时，向%d祈求协助吧。”",
         "“在%ns内殿里将无处可躲。”",
         "“对付%n，你最好的机会就是不停移动。”",
         "“别被%ns巢穴里的巨大宝藏分了心。专心找%o。”",
         "“%oC是%n唯一真正惧怕的东西。”",
         "“别被%ns体型给骗了。她动作很快，而且据说她会使用魔法。”",
         "“我很想派一队%gP跟你一起去，但我们需要全部的力量来保卫自己。”",
         "“记住，时时刻刻都要保持%a。这是你的力量所在。”",
         "“要是我们有一个反射护身符，这一切就不会发生了。”",
      },
      firsttime = {
         synopsis = "[你回到了%H，但这里有些不对劲。]",
         output = "text",
         text = [[你沿着一段依稀熟悉的阶梯往下走，你记得在你踏上灵境追寻时，%l曾带你
看过这里。

你回到了%H，但这里似乎有些不对劲。外侧洞穴那平常的烟雾与火光都不见
了，潮湿的空气中弥漫着一股令人不安的寂静。]],
      },
      goal_first = {
         synopsis = "[你进入了一个巨大的洞窟。%nC就在这里。]",
         output = "text",
         text = [[你发现自己身处一个巨大的洞窟中，墙壁打磨得十分光滑，却仍可看出被火
焰烧灼过的痕迹。

骨头散落一地，到处都是散乱的物品。空气中弥漫着令人窒息的硫磺烟味。

%nC清晰可见，但%nh似乎正在沉睡。]],
      },
      goal_next = {
         text = "你又一次来到了%n的巢穴。",
      },
      gotit = {
         synopsis = "[%oC让你充满了力量感。]",
         output = "text",
         text = [[当你拿起%o时，起初它似乎很沉重，但当你握住它，力量便流进了你的双臂。

你突然感到充满了力量，仿佛没有任何东西能挡住你的去路。]],
      },
      guardtalk_after = {
         "“雨水回来了，大地又重新变得苍翠。”",
         "“和平回来了，感谢%d吧！”",
         "“欢迎回来！你找到%o了吗？”",
         "“那么，%p，跟我们说说你和%n交战的故事吧。”",
         "“%lC老了。也许在他升天之后，会由你来领导我们。”",
      },
      guardtalk_before = {
         "“自从巨人们封住了我们通往外面世界的路，我们就没办法采集到那么多食物了。”",
         "“自从%n派来她的爪牙，我们就一直不停地在战斗。”",
         "“我听说你的灵境追寻很成功。是真的吗？”",
         "“那么，告诉我，%p，你过得怎么样？”",
         "“%lC老了。我们不知道他升天之后谁会来领导我们。”",
      },
      hasamulet = {
         synopsis = "[“把护身符带到星界%d的祭坛上献上它。”]",
         output = "text",
         text = [[“看来你成功了，%p。

“既然彦多护身符已经是你的了，以下是你必须做的事：

“往上走，回到露天之处。届时你所携带的护身符将带你进入星界，在那里，
%d的大神殿将其影响力散布到我们整个世界。

“在祭坛上献上护身符。如此%d便将至高无上！”]],
      },
      killed_nemesis = {
         text = [[%nC倒向地面，她的几颗头颅胡乱甩动。当她死去时，一团有毒的烟雾在她
周围翻腾而起。]],
      },
      leader_first = {
         synopsis = "[“你回来了。我们迫切需要你的帮助。”]",
         output = "text",
         text = [[“你从灵境追寻中回来了，%p。感谢%d。

“我们迫切需要你的帮助，我的%S。

“但首先，我必须看看你是否已有能力承担我要交给你的任务。”]],
      },
      leader_last = {
         synopsis = "[“你背叛了%L之道。滚吧！”]",
         output = "text",
         text = [[“%pC！你已决定了我们的命运。你似乎无法改过自新，所以我必须另选他人
来取代你。

“滚出%H！你选择了%C之道，而非真正的%L之道，背叛了我们。

“在我们眼中，你已不复存在。”]],
      },
      leader_next = {
         text = "“你又回到我们身边了，%p。让我看看你现在是否准备好了。”",
      },
      leader_other = {
         text = "“啊，%p。你终于准备好了吗？”",
      },
      locate_first = {
         synopsis = "[你%x许多巨大的爪痕，闻到腐肉的气味，还注意到一些骨头。]",
         output = "text",
         text = [[你%x地上有许多巨大的爪痕。前方的地道比你以前去过的任何洞穴群里的大
多数地道都还要宽大。

你的鼻子嗅到里面传来腐肉的气味，地道两侧散落着骨头。]],
      },
      locate_next = {
         text = "你又一次接近了%i。",
      },
      nemesis_first = {
         synopsis = "[%nC威胁要吃掉你。]",
         output = "text",
         text = [[“所以，%l的追随者，你想闯入%n的巢穴。只有我的食物才准来这底下。准
备被吃掉吧！”]],
      },
      nemesis_next = {
         text = [[“所以，你又来面对我了，%c。从来没有人能从我手中逃脱。现在我要杀了
你。”]],
      },
      nemesis_other = {
         text = "“你越来越烦人了，%c。准备受死吧。”",
      },
      nemesis_wantsit = {
         text = "“我要从你手中夺走%o，%c。你会死的。”",
      },
      nexttime = {
         text = "你又一次回到了%H。",
      },
      offeredit = {
         synopsis = "[“带着%o走吧。它会在你寻找彦多护身符时帮助你。”]",
         output = "text",
         text = [[%lC瞥见你身上的%o。他微笑着说：

    你做到了！我们得救了。但我担心%o永远会是
    %C势力的目标，他们会想将它据为己有。

    为了避免更多麻烦，我希望你，%p，把%o带走。
    它会在你寻找彦多护身符时帮助你。]],
      },
      offeredit2 = {
         synopsis = "[“你现在是%o的守护者了。回到%Z去寻找护身符。]",
         output = "text",
         text = [[%l自豪地握了握%o，然后看着你。

“你现在是它的守护者了，是时候继续寻找护身符了。%Z正等着你穿过带你
来此的魔法传送门归去。”]],
      },
      othertime = {
         text = [[不知为何，你觉得这也许是你最后一次进入%H了。]],
      },
      posthanks = {
         text = [[“%pC！欢迎回来。你为%d夺回护身符的任务进行得如何？”]],
      },
   },
   Hea = {
      assignquest = {
         synopsis = "[前往%i，从%n手中夺回%o。]",
         output = "text",
         text = [[你第一次察觉到%ls脸上露出了微笑。

    “为了准备这项任务，你确实已经学会了我们所能教你的一切。
    让我告诉你我所知道的症状，希望你能找到治疗之道。

    “不久前，可怕的%nt被众神愚弄，以为%nh能用%o
    找到治愈衰老的方法。想想看，永恒的青春！但%nj健康，
    是靠着吸取%ni周遭之人的生命力而得来的。

    “他已经耗尽了%nj手边的健康之人，现在%nh企图把%nj
    影响力延伸到我们的世界。你必须从%ni手中夺回%o，
    破除这个咒语。

    “你必须穿越沼泽前往%i，再从那里沿着小径前往%ns
    岛上巢穴。要小心。”]],
      },
      badalign = {
         synopsis = "[等你更加%a之后再回来。]",
         output = "text",
         text = [[“你已学会了许多有益的疗法，但你也必须知道何种药对何种病。这就是为
什么%ds教诲是你训练的一部分。

“等你医治好你自己，再回到我们这里来。”]],
      },
      badlevel = {
         synopsis = "[你的经验太浅。等你成为%Ra之后再回来。]",
         output = "text",
         text = [[“唉，%p，你的经验还太浅，无法应付这种任务的严酷考验。在我能问心无
愧地派你去执行这项任务之前，你必须能运用植物学、炼金术和兽医方面的
知识。

“等你配戴上%Ra的双蛇杖时再回来。”]],
      },
      discourage = {
         "“让你试着使用%o，还不如把手术刀交给巫师！”",
         "“既然我能在%l被%lj%gP包围时打击他，想想看你独自一人在这里，我能把你怎么样。”",
         "“我会让我的%Rp把你的骨灰制成药剂。”",
         "“就在我们说话的同时，哈迪斯正在召集你的病人们来陪你。”",
         "“收拾完你之后，我也会毁掉%l。”",
         "“如果你还想离开这里，就得先杀了我。”",
         "“我要把你的头插在我的双蛇杖上，让大家都看看。”",
         "“你袋子里没有任何药材能治好我这个病！”",
         "“别打得太拼命，我要的是你强壮的灵魂，不是虚弱的！”",
         "“你应该在兽医那阶段就停止学业的。”",
      },
      encourage = {
         "“记住，%p，手术前一定要洗手。”",
         "“%nC并没有属于%nj真正魔法。这就是%nh的弱点。”",
         "“如果你一直忠于%d，你就能运用%o的力量。”",
         "“带上解毒剂吧。”",
         "“记住这点，%n能扭曲%o的力量，用来伤人而非治病。”",
         "“我已派人去请喀戎了，但恐怕他会来得太迟。”",
         "“也许等你回来时，蛇又会开始蜕皮了。”",
         "“就在我们说话的同时，瘟疫越来越严重了。快点，%p！”",
         "“%n已在这片土地上惹了许多次麻烦。是时候像根除%nh造成的疾病那样根除%nh了。”",
         "“%n只有一只眼睛，应该很容易就能弄瞎。记住这点。”",
      },
      firsttime = {
         synopsis = "[你回到了%H，必须找到%l。]",
         output = "text",
         text = [[是什么魔法把你带回了%H？新点燃的火葬堆气味告诉你，曾在这里施行的治
愈之力出了问题。

药材花园里没有采药人在照料，而那些过去常来求医的平民百姓又到哪里去
了？

你知道你必须尽快前往学院，前往%ls诊疗所，查明你不在时发生了什么事。]],
      },
      goal_first = {
         synopsis = "[你抵达了%n的巢穴。从%ni手中夺走%o。]",
         output = "text",
         text = [[恶名昭彰的%n之岛已在你的视线之内。即使是%l的话语，也没让你对眼前这
一切做好准备。

病患的哀号刺痛着你的耳朵，你硬起心肠，加紧完成你的任务。也许有了%o，
你回程时就能治好他们，但不是现在。]],
      },
      goal_next = {
         text = "你又一次%x远处的%n之岛。",
      },
      gotit = {
         synopsis = "[你感觉到%o的治愈之力，应该把它交还给%l。]",
         output = "text",
         text = [[当你拿起%o时，你感觉到它的治愈之力开始温暖你的灵魂。你咒骂宙斯把它
从合法的主人那里夺走，但至少你希望%l能再次善用它。]],
      },
      guardtalk_after = {
         "“你读过那篇关于水蛭疗法的新论文了吗？”",
         "“在你的盾牌上画个红色双蛇杖，怪物就不会打你了。”",
         "“你感觉怎么样？也许好好放个血能让你精神好一点。”",
         "“你听说过那个荒谬的新理论吗？说疾病是由微小的生物引起，而不是体液失调。”",
         "“我看到你带来了%o，现在你可以治好这场瘟疫了！”",
      },
      guardtalk_before = {
         "“你读过那篇关于水蛭疗法的新论文了吗？”",
         "“在你的盾牌上画个红色双蛇杖，怪物就不会打你了。”",
         "“我的字写得太工整，所以他们要把我降一级。”",
         "“我听说连%l都没能治好喀戎。”",
         "“我们认为%n利用%nj炼金术士和%o，在葛汗诺姆散播了一种新疾病，我们称之为‘感冒’。”",
      },
      hasamulet = {
         synopsis = "[“你夺回了护身符。前往星界，把它归还给%d。”]",
         output = "text",
         text = [[“啊，你夺回了护身符，%p。做得好！

“现在，你应该知道你必须穿越元素界前往星界，在那里把护身符归还给%d。
去吧，愿我们的祈祷如风一般在你背后推动你。”]],
      },
      killed_nemesis = {
         synopsis = "[%nC在%nh临死前诅咒了你。]",
         output = "text",
         text = [[%n伤痕累累的躯体瘫倒在地，喘着气吐出最后的诅咒：

    “你打败了我，%p，但我一定会报仇。
    怎么报，我不会说，但这个诅咒将如同癌症一般
    缠着你。”

说完，%n便死了。]],
      },
      leader_first = {
         synopsis = "[%l因与%n的战斗而虚弱不堪。%lH想要检查你。]",
         output = "text",
         text = [[%l虚弱地抬起%lj头看着你。

“很高兴再见到你，%p。我看见你眼中的担忧，但别为我担心。我还没准备
好去见哈迪斯。为了抵挡%n，我们已耗尽了大部分的治愈之力。我需要你充
沛的力量来延续我们的工作。

“靠近一点，让我把手放在你身上，判断你是否具备完成这项使命所需的技
能。”]],
      },
      leader_last = {
         synopsis = "[你是个失败的医者。]",
         output = "text",
         text = [[“你辜负了我们，%p。你是个庸医！一个骗子！

“哈迪斯要是听到你又在毫无戒心的人身上施展你的医术，一定会很高兴。”]],
      },
      leader_next = {
         text = [[“你又回到我这里了，%p。我感觉到每次你回来，我们这片土地的胸膜炎和
各种疾病都开始感染你。让我们向%d祈祷，希望你在被恶劣的体液击倒之前，
就能为你的任务做好准备。”]],
      },
      leader_other = {
         text = [[“喀戎倒下了，赫尔墨斯倒下了，我还要告诉你什么，才能让你明白你的使
命有多重要！希望你这次是做好准备才来的。”]],
      },
      locate_first = {
         synopsis = "[你抵达了%i，但情况不太对劲。]",
         output = "text",
         text = [[你站在%i的入口前。建筑物里传来奇怪的抓挠声。

你周围沼泽般的地面似乎散发着疾病的臭味。]],
      },
      locate_next = {
         text = "你又一次站在%i的入口前。",
      },
      nemesis_first = {
         synopsis = "[“我要夺走你的性命，然后打倒%l。”]",
         output = "text",
         text = [[“他们派你来是犯了个错误，%p。

“等我把你的青春加到我身上，要打倒%l就更容易了。”]],
      },
      nemesis_next = {
         text = "“跟你的病人不一样，你好像总是会回来呢，%p！”",
      },
      nemesis_other = {
         text = "“你想要哪一种呢，%p？脓疮、胸膜炎，还是痉挛？”",
      },
      nemesis_wantsit = {
         text = [[“我要从你手中夺回%o，%r。你别想活着逃出这里。”]],
      },
      nexttime = {
         text = [[有了上次的经历，你早料到会来到这里，但你绝没料到情况会变得这么糟。
这次你一定要成功。]],
      },
      offeredit = {
         synopsis = "[%l触碰了%o，并吩咐%lj%gP也这么做，然后要你带着它走。]",
         output = "text",
         text = [[%l一看到%o，%lh便召集了%lj%gP。

%l轻轻伸出手，触碰了%o。他吩咐每一个聚集而来的人都照做。当大家都触
碰完毕，%lh便对你说话。

    “既然我们已恢复了力量，就能战胜这场瘟疫。你必须带着
    %o，去为你接下来受召前往的世界恢复生机。
    我真希望你能骑着喀戎走完你的旅程，但我需要他帮我
    散播疗方。现在就去，继续你的旅程吧。”]],
      },
      offeredit2 = {
         synopsis = "[%l要你保管%o，回到%Z去寻找护身符。]",
         output = "text",
         text = [[%l一边看着你，一边小心翼翼地拿着%o。

“你现在是它的守护者了，是时候继续寻找护身符了。%Z正等着你穿过带你
来此的魔法传送门归去。”]],
      },
      othertime = {
         text = [[你又一次%x远处的%H。

死亡与疾病的气味弥漫在空气中。你不必是%Ra也知道，%n就快要胜利了。]],
      },
      posthanks = {
         text = [[“你又回到我们这里了，%p。你不在的时候我们过得还不错，对吧？你寻找
护身符的任务进行得如何？”]],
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
