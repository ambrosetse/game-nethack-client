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
         "“회개하라, 그리하면 구원받으리라!”",
         "“그대의 오만함에 대한 대가를 치르게 되리라!”",
         "“머지않아, 내 아이여, 그대는 그대의 창조주를 만나게 되리라.”",
         "“위대한 %D께서 너의 죄값을 치르게 하라고 나를 보내셨다!”",
         "“이제 %D의 분노가 너에게 내리리라!”",
         "“이제 그대의 목숨은 %D의 것이다!”",
         "“그대는 마지막 축복을 받기를 원하는가?”",
         "“그대는 신 없는 공허에 지나지 않는다.”",
         "“그대는 부적을 찾을 자격이 없다.”",
         "“스페인 종교 재판을 예상한 자는 아무도 없지!”",
         "“그대에게 심판이 내려졌다, %p.”",
         "“그대의 심판의 날이 다가왔다, %p.”",
         "“그대는 그 죄로 %D 앞에 끌려가게 되리라!”",
         "“%D을(를) 증인으로 삼아, 내 그대를 쓰러뜨리리라.”",
      },
      banished = {
         synopsis = "[%d에 대한 충성을 저버린 탓에 당신은 %H에서 추방되었다.]",
         output = "text",
         text = [[“당신은 한때 당신 자신도 그러했듯 %d께 충성하는 모든 이들을
배신했다. %d께 바친 나의 충성은 굳건하니, 나는 당신이 한 일을
용서할 수도, 받아들일 수도 없다.

이곳을 떠나라. 당신은 다시는 %H에 발을 들이지 못할 것이다. 당신이
찾던 것은 이제 영원히 잃어버렸다. 개방의 종 없이는 부적을 가진
자가 머무는 곳에 결코 들어갈 수 없을 테니까.

가라! 당신은 이곳에서 추방되었다.]],
      },
      demon_cuss = {
         "“네놈의 돌대가리를 보고 처음엔 석상인 줄 알았다.”",
         "“여기 자주 오나?”",
         "“고통이 네놈을 흥분시키느냐? 채찍이 더 좋으냐?”",
         "“네 폐를 뜯어낼 때 간지러울 것 같으냐?”",
         "“점액이나 먹고 죽어라!”",
         "“어서 가서 엄마나 데려와라! 기다려 주지.”",
         "“유니콘 떼하고 등 짚고 넘기나 하러 가라!”",
         "“술을 마셨느냐, 아니면 원래 그렇게 굼뜬 거냐?”",
         "“이번엔 엉덩이 몇 대로 봐주지만, 다시는 이러지 마라.”",
         "“너보다 똑똑한 (그리고 예쁜) 산성 덩어리도 봤다.”",
         "“봐라! 신발끈이 풀렸다!”",
         "“맙소사! 나를 웃겨 죽일 셈이냐?”",
         "“도망쳐라! 살아남아 다음에 또 도망치거라!”",
         "“싸움 솜씨는 옷 입는 솜씨보다는 낫길 바란다!”",
         "“네놈과 네 사촌 사이라면 메두사 쪽이 더 예쁘다.”",
         "“아까 저쪽 시체를 보고 이상하게 동하던데, 응, 이 망나니야?”",
         "“고무호스나 코에 꽂아라!”",
         "“정말이지, 네 시체도 지금보다 더 냄새나진 않겠군!”",
         "“잠깐! 공평하게 그리드 버그로 변신해 주마!”",
         "“부적을 왜 찾느냐? 어차피 잃어버릴 텐데, 멍청아.”",
         "“코미디언이나 해라, 실력이 그렇게 웃기니!”",
         "“눈빛이 하도 멍해서 떠다니는 눈인 줄 알았다!”",
         "“네 머리는 마인드 플레이어도 먹기 싫어할 거다!”",
         "“너를 사랑할 수 있는 건 거울에 비친 너뿐이다!”",
         "“몸냄새 좀 가릴 생각은 안 해 봤느냐?”",
         "“멈춰라! 네 얼굴은 정말 지독한 고문이로구나!”",
         "“네 쪽으로 방귀라도 뀌어 주고 싶지만, 그러면 네 냄새가 오히려 나아질지도 모르겠군!”",
      },
      legacy = {
         synopsis = "[%dC께서 %dI 대신 옌더의 부적을 되찾도록 당신을 선택하셨다.]",
         output = "menu",
         text = [[%d의 책에 이렇게 적혀 있다:

    창조 이후, 잔혹한 신 몰록은 창조주 마르두크의
    권위에 반기를 들었다. 몰록은 마르두크에게서 신들의
    유물 중 가장 강력한 옌더의 부적을 훔쳐, 지하 세계
    게헨놈의 어두운 동굴에 숨겼다. 그는 지금 그곳에
    숨어 때를 기다리고 있다.

당신의 %G %d께서는 부적을 손에 넣어, 그것으로 다른 신들 위에
마땅한 지위를 얻고자 하신다.

갓 수련을 마친 %r인 당신은 태어날 때부터 %d의 도구가 될 것이라
예언되어 왔다. 당신은 당신의 신을 위해 부적을 되찾거나, 그 시도
중에 죽을 운명이다. 운명의 시간이 왔다. 우리 모두를 위하여:
%d와(과) 함께 용감히 나아가라!]],
      },
-- starting with 'pauper' option set, last paragraph differs from normal legacy
      pauper_legacy = {
         synopsis = "[%dC께서 %dI 대신 옌더의 부적을 되찾도록 당신을 선택하셨다.]",
         output = "menu",
         text = [[%d의 책에 이렇게 적혀 있다:

    창조 이후, 잔혹한 신 몰록은 창조주 마르두크의
    권위에 반기를 들었다. 몰록은 마르두크에게서 신들의
    유물 중 가장 강력한 옌더의 부적을 훔쳐, 지하 세계
    게헨놈의 어두운 동굴에 숨겼다. 그는 지금 그곳에
    숨어 때를 기다리고 있다.

당신의 %G %d께서는 부적을 손에 넣어, 그것으로 다른 신들 위에
마땅한 지위를 얻고자 하신다.

수련을 받지 못한 %r인 당신은 %d의 도구가 될 준비를 제대로 갖추지
못했다. 그럼에도 당신은 당신의 신을 위해 부적을 되찾거나, 그 시도
중에 죽을 운명이다. 운명의 시간이 왔다. 우리 모두를 위하여:
%d와(과) 함께 용감히 나아가라!]],
      },
      quest_complete_no_bell = {
         text = [[“%n이(가) 숨겨 두었던 은종은 옌더의 부적을 찾는 데 꼭 필요할
것이다.”]],
      },
      quest_portal = {
         output = "pline",
         text = [[%l에게서 희미한 텔레파시 메시지가 전해졌다:
%H에서 당신의 도움이 급히 필요하다!
……한 전송 장치를 찾아라.
마지막 메시지는 제대로 알아들을 수 없었다.]],
      },
      quest_portal_again = {
         text = "%l께서 도움을 간청하는 것이 다시 느껴진다.",
      },
      quest_portal_demand = {
         text = "%l께서 당신의 출두를 요구하는 것이 다시 느껴진다.",
      },
   },
   Arc = {
      assignquest = {
         synopsis = "[%nC이(가) %o을(를) 훔쳤다. %i 탐색, %ni 격퇴, %O 회수.]",
         output = "text",
         text = [[“%na이(가) %o을(를) 훔쳐 간 탓에 학교가 위기에 처했네. 그것이
없으면 대학 이사회는 머지않아 우리의 연구 보조금을 취소할 수밖에
없을 걸세.

“자네는 %i의 입구를 찾아야 하네. 그 안에서 %n을(를) 만나게 될
걸세.

“그런 다음 %n을(를) 쓰러뜨리고 %o을(를) 내게 가져와야 하네.

“그래야만 이 학교를 문 닫게 할지도 모르는 예산 삭감을 막을 수
있네.

“%d의 지혜가 자네를 인도하기를.”]],
      },
      badalign = {
         synopsis = "[“%pC, 자네는 %a의 길에서 벗어났네. 스스로를 정화하게!”]",
         output = "text",
         text = [[“%pC! 자네가 엉성한 기법을 쓰고 있다고 들었네. 요즘 자네의 성과는
%ra에게 걸맞다고 하기 어렵군!

“어찌 %a의 길에서 벗어날 수 있단 말인가? 여기서 나가게. 스스로를
정화한 뒤에야 돌아오게.”]],
      },
      badlevel = {
         synopsis = "[%pC, 일개 %r은(는) 경험이 너무 부족하다.]",
         output = "text",
         text = [[“%p, 자네는 아직 이토록 힘든 임무를 맡기에는 경험이 부족하네. 일개
%r(으)로서는 요구되는 시련을 견디고 살아남을 수 없을 걸세. 가서
모험으로 더 많이 배운 뒤에 다시 오게.”]],
      },
      discourage = {
         "“최선을 다해 보아라, %p. 너는 나를 쓰러뜨릴 수 없다.”",
         "“네가 아직 숨을 쉬는 동안 네 몸에서 살점을 찢어 주마!”",
         "“먼저 너, %p. 그다음엔 네 스승 %l을(를) 없애 주마.”",
         "“벌써 지쳤느냐, %p? 나는 주인에게서 힘을 얻으니 지칠 리 없다!”",
         "“네 육신에서 영혼을 뜯어내 삼켜 주마!”",
         "“너는 지나치게 %a 성향이다. 그것이 너를 약하게 만들지. 너는 이곳에서 죽을 것이다.”",
         "“%d은(는) 너를 버렸다! 이제 너는 끝이다!”",
         "“일개 %r 따위가 나를 쓰러뜨릴 수 있을 것 같으냐!”",
         "“네가 %l이(가) 보낼 수 있는 최고라면, 나는 두려울 것이 없다.”",
         "“죽어라, %c! 네 시체를 전리품으로 전시해 주마.”",
      },
      encourage = {
         "“조심하게, %n은(는) 강하고 교활하네.”",
         "“%i의 입구를 찾으려면 많은 함정을 지나야 하네.”",
         "“%nt은(는) 마법 냉기 공격에 약할지도 모르네.”",
         "“%n을(를) 만나거든 %d께 기도하게.”",
         "“%n을(를) 없애야 하네. 그렇지 않으면 그것이 자네를 쫓아올 걸세.”",
         "“%oC은(는) 강력한 부적이네. 그것이 있으면 %n을(를) 없앨 수 있네.”",
         "“%d의 축복과 함께 나아가게.”",
         "“내 %gP에게 자네가 돌아오는지 지켜보라고 하겠네.”",
         "“참된 %a의 길에서 벗어나지 말게.”",
         "“가까이 가면 %o의 기운을 느낄 수 있을지도 모르네.”",
      },
      firsttime = {
         synopsis = "[%H에 도착했지만, 모든 것이 평온하지는 않다.]",
         output = "text",
         text = [[갑자기 낯익은 풍경 속에 서 있다. 저 멀리 보이는 건물들은 당신의 옛
모교인 것 같지만, 무언가 잘못되었다. 최근에 폭동이라도 일어났거나,
%H이(가) 포위 공격을 받은 것만 같다.

창문은 모두 판자로 막혀 있고, 입구 주변에는 물건들이 흩어져 있다.

멀리서 기묘하고 불길한 형체들이 움직이는 것 같다.]],
      },
      goal_alt = {
         text = "%ns 소굴로 돌아왔다.",
      },
      goal_first = {
         synopsis = "[이 기묘한 느낌은 %o의 존재가 틀림없다.]",
         output = "text",
         text = [[기묘한 느낌이 밀려오고, 당신은 %l의 수많은 강의에서 배운 것들을
떠올린다.

이 느낌은 %o의 존재가 틀림없다는 것을 깨닫는다.]],
      },
      goal_next = {
         text = "%o의 익숙한 기운이 허공에 감돈다.",
      },
      gotit = {
         synopsis = "[%o의 힘이 온몸에 흐른다! 이것을 %l에게 돌려드려야 한다.]",
         output = "text",
         text = [[%o의 힘이 온몸에 흐른다! 지금이라면 옌더의 마법사 본인과 맞서도
이길 수 있을 것 같지만, %o을(를) %l에게 돌려드려야 한다는 것을
알고 있다.]],
      },
      guardtalk_after = {
         "“요전 날 밤에 래시 라루가 나오는 ‘올드 와이오밍의 노래’ 봤어?”",
         "“이봐, 환각의 물약 팔 거 있어?”",
         "“이제 정교수 승진은 따 놓은 당상이겠네.”",
         "“그래서, %n하고 입학시험 중에 뭐가 더 끔찍했어?”",
         "“%oC도 대단하지만, 내가 발굴한 뼈에는 못 미치지!”",
      },
      guardtalk_before = {
         "“요전 날 밤에 래시 라루가 나오는 ‘올드 와이오밍의 노래’ 봤어?”",
         "“이봐, 환각의 물약 팔 거 있어?”",
         "“%l께서 지난번 발굴에서 가져오신 유물 봤어?”",
         "“그럼 *너는* 우리가 어떤 종에서 진화했다고 생각해?”",
         "“네가 바로 %ls 수제자로구나! 그분이 너한테서 뭘 보셨는지 모르겠네.”",
      },
      hasamulet = {
         synopsis = "[부적을 아스트랄계로 가져가 %d의 제단에 바쳐라.]",
         output = "text",
         text = [[“축하하네, %p. 과연 그 마법사와 몰록의 하수인들을 이겨 낼 자가
있을까 궁금했다네. 이제 자네는 마지막 모험을 떠나야 하네.

“부적을 가지고 아스트랄계로 가는 길을 찾게. 그곳에서 %d의 제단을
찾아 그 제단에 부적을 바쳐 자네의 운명을 완수해야 하네.

“기억하게, 이제 자네의 길은 언제나 위쪽이어야 하네.”]],
      },
      killed_nemesis = {
         text = "%n의 몸이 유독한 연기 속으로 흩어졌다.",
      },
      leader_first = {
         synopsis = "[“돌아왔군, %p. 어려운 임무가 기다리고 있네.”]",
         output = "text",
         text = [[“마침내 돌아왔군, %p. 자네는 언제나 내 가장 유망한 제자였지.
자네가 경력상 가장 어려운 임무를 맡을 준비가 되었는지 보도록
하지.”]],
      },
      leader_last = {
         synopsis = "[“%pC, 자네는 우리를 실망시켰네. 꺼지게!”]",
         output = "text",
         text = [[“%p, 자네는 우리를 실망시켰네. 내 공들인 가르침이 모두 헛수고였어.
꺼지게! 자네의 이 학교 종신 재직권은 취소되었네!

“자네는 이 직업의 수치야!”]],
      },
      leader_next = {
         text = [[“%p, 다시 내 앞에 섰군.
그동안 경험을 쌓았는지 보도록 하지.”]],
      },
      leader_other = {
         text = [[“%p, 또 한 번 현장에서 돌아왔군.
이제는 반드시 해내야 할 임무를 맡을 준비가 되었나?”]],
      },
      locate_first = {
         synopsis = "[이 불길한 건물에 %i의 입구가 숨겨져 있는 것이 틀림없다.]",
         output = "text",
         text = [[눈앞에 평원이 펼쳐진다. 평원 너머에는 불길한 건물이 서 있다.

곧 %i의 입구를 찾게 될 것 같은 느낌이 든다.]],
      },
      locate_next = {
         text = "다시 한 번 %i의 입구 근처에 왔다.",
      },
      nemesis_first = {
         synopsis = "[“덤벼라, %p. 너를 없애 주마!”]",
         output = "text",
         text = [[“그래, %p. 네 스승 %l조차 실패했는데, 네가 %o을(를) 되찾을 수 있을
것 같으냐.

“덤벼라, 최선을 다해 보아라! 너를 없애고 네 뼈를 갉아 먹어 주마.”]],
      },
      nemesis_next = {
         synopsis = "[“또 나를 이기려 드느냐, %p? 너는 결코 %o을(를) 되찾지 못한다.”]",
         output = "text",
         text = [[“또 나를 이기려 드는 거냐, %p? 좋다, 너는 또 실패할 것이다.

“너는 결코 %o을(를) 되찾지 못한다.

“네 영혼을 기원의 차원으로 데려가 내 주인의 즐거움으로 삼아 주마.”]],
      },
      nemesis_other = {
         text = "“아직도 포기하지 않는구나, %p! 좋다. 이제 죽어라!”",
      },
      nemesis_wantsit = {
         text = [[“네게서 %o을(를) 빼앗고, %p, 네 내장을 포식해 주마!”]],
      },
      nexttime = {
         text = "다시 한 번 %H에 돌아왔다.",
      },
      offeredit = {
         synopsis = "[%lC께서 이제부터 %o을(를) 지키라고 당신에게 이르셨다.]",
         output = "text",
         text = [[%lC께서 %o에 잠시 손을 대고 그 속을 들여다보시더니, 당신에게 미소
지으며 말씀하신다:

“잘했네, %p. 자네는 %n을(를) 쓰러뜨리고 %o을(를) 되찾았네. 하지만
이것이 여기서는 결코 안전하지 못할까 두렵네.

부디 %o을(를) 가지고 가게. %p, 이제는 자네가 나보다 훨씬 잘 지킬
수 있을 걸세.

%d의 축복이 자네를 따르고 지켜 주기를.”]],
      },
      offeredit2 = {
         synopsis = "[“마법 차원문 너머 %Z에서 부적 탐색을 다시 시작하게.”]",
         output = "text",
         text = [[“조심하게, %p! %oC은(는) 깨질 수도 있는데, 그러면 비극적인
손실일세. 이제 자네가 그 수호자이니, 부적 탐색을 다시 시작할 때가
되었네. 자네를 이곳에 데려온 마법 차원문을 지나 %Z(으)로 돌아가게.
그곳이 자네를 기다리고 있네.”]],
      },
      othertime = {
         text = [[%H에 돌아왔다.
이번이 이곳에 오는 마지막이 될지도 모른다는 묘한 느낌이 든다.]],
      },
      posthanks = {
         synopsis = "[“%d을(를) 위해 옌더의 부적을 되찾는 임무는 진척이 있나?”]",
         output = "text",
         text = [[“돌아온 걸 환영하네, %p. %d을(를) 위해 옌더의 부적을 되찾는 임무는
진척이 있나?”]],
      },
   },
   Bar = {
      assignquest = {
         synopsis = "[“%n을(를) 찾아 %ni을(를) 쓰러뜨리고 %o을(를) 우리에게 가져오라.”]",
         output = "text",
         text = [[“세상이 너의 도움을 절실히 필요로 한다, %p.

“여섯 달쯤 전, 나는 %n(이)라 불리는 수수께끼의 마법사가 %ni 주위에
수많은 무뢰배와 도적 떼를 모으기 시작했다는 것을 알았다.

“거의 같은 무렵, 네가 한때 함께 말을 달리던 이 사람들이 투란의
대상(隊商)에게서 강력한 마법 부적인 %o을(를) ‘해방’시켰다.

“%nC와(과) %nj 검은 무리가 %i을(를) 휩쓸어 그곳 사람들을 무찌르고
사막으로 내몰았다. 그는 %o을(를) 빼앗아 그것을 %nj 뜻에 굴복시키려
하고 있다. 나는 운명의 흐름에 생긴 미묘한 변화를 감지하고 이
사람들과 합류했다. 그리고 너를 부르는 전갈을 보냈다.

“%n이(가) %o을(를) %nj 뜻에 굴복시킨다면, 그는 거의 무적이 될
것이다. 그러면 온 세상 사람들의 마음을 노예로 삼을 수 있게 되겠지.
너만이 유일한 희망이다. 신들이 너에게 미소 짓고 있으니, %d께서
뒤에 계신 한 너만이 %n을(를) 쓰러뜨릴 수 있다.

“너는 %i(으)로 가야 한다. 그곳에서 %n을(를) 추적해 %ni을(를)
쓰러뜨리고, %o을(를) 우리에게 가져오라. 그래야만 세상이 안전해질
것이다.”]],
      },
      badalign = {
         synopsis = "[“너는 %a의 길에서 벗어났다. 속죄한 뒤에 돌아오라.”]",
         output = "text",
         text = [[“%pC! 너는 %a의 길에서 벗어났다! 이런 상태로 %n에게 맞선다면, 그는
틀림없이 네 영혼을 노예로 삼을 것이다. 너의 유일한 희망, 그리고
우리의 희망은 너의 정화에 달려 있다. 가라, 준비가 되었다고
느껴지면 돌아오라.”]],
      },
      badlevel = {
         synopsis = "[“너는 경험이 너무 부족하다. %Ra이(가) 되면 돌아오라.”]",
         output = "text",
         text = [[“%p, 아무래도 너는 아직 %n에게 맞서기엔 경험이 부족한 것 같다.
%d의 도움을 받는 %Ra만이 %ni을(를) 쓰러뜨리기를 바랄 수 있다.”]],
      },
      discourage = {
         "“오늘 밤 내 애완동물들이 네 시체로 만찬을 즐기겠군!”",
         "“%ra치고는 한심하기 짝이 없군.”",
         "“도망칠 수 있을 때 도망쳐라, %c. 내 다음 주문이 너의 마지막이 될 테니.”",
         "“네 가죽으로 내 다음 마법서를 제본해 주마.”",
         "“이제 %d도 너를 지켜 줄 수 없다. 너는 여기서 죽는다.”",
         "“너의 %a 성향이 너를 약하게 만든다. 너는 나를 이길 수 없다.”",
         "“덤벼라, %c. 너를 죽인 다음 무리를 풀어 네 부족을 치게 하마.”",
         "“네가 죽고 나면 내 무리가 %l와(과) 네 부족을 끝장낼 것이다.”",
         "“싸워라, %c. 아니면 위대한 %n이(가) 두려우냐?”",
         "“너는 실패했다, %c. 이제 나의 승리는 완벽하다.”",
      },
      encourage = {
         "“%nC은(는) 어둠의 마술에 능하지만, 차가운 강철에 무적은 아니다.”",
         "“%n은(는) 위대한 마법사임을 잊지 마라. 그는 아틀란티스 시대에 살았던 자다.”",
         "“네가 실패한다면, %p, 나는 이 사람들을 오래 지켜 줄 수 없을 것이다.”",
         "“%i에 들어가려면 아주 은밀하게 움직여야 한다. 무리가 경계를 서고 있을 테니.”",
         "“필요할 때에는 %d께 기도하라.”",
         "“%d께서 너를 지키고 네 발걸음을 이끄시기를.”",
         "“%o을(를) 손에 넣거든 행운을 위해 지니고 다녀라.”",
         "“나는 %ns 마술에 맞설 수 없다. 하지만 %d께서 너를 도우실 것이다.”",
         "“%n을(를) 두려워하지 마라. 너라면 %ni을(를) 쓰러뜨릴 수 있다는 걸 안다.”",
         "“네 앞에는 위대한 길이 놓여 있다, %p. 하지만 %n을(를) 쓰러뜨린 다음의 일이다.”",
      },
      firsttime = {
         synopsis = "[%H 근처에 이르렀지만, 가까이에서 사악한 마법이 느껴진다.]",
         output = "text",
         text = [[당신은 경계하며 주위를 살핀다. 온 감각이 위험의 기미를 놓치지
않으려 곤두서 있다. 저 멀리 %H의 낯익은 윤곽이 %x.

그런데 %l께서 왜 저기에 계시는 걸까, 하는 생각이 든다.

갑자기 공기 중에 감도는 사악한 마법의 기운을 감지하고 목덜미의
털이 곤두선다.

당신은 생각할 겨를도 없이 무기를 꺼내 들고 나지막이 중얼거린다:

    “%d께 맹세코, 오늘 피를 보게 되리라.”]],
      },
      goal_first = {
         synopsis = "[이곳이 틀림없이 %n의 소굴이다.]",
         output = "text",
         text = [[주위의 공기 자체에서 어떤 힘이 느껴져 목덜미의 털이 곤두선다.
돌아서 달아나고 싶게 만드는 원초적인 공포를 애써 억누른다. 이곳이
틀림없이 %n의 소굴이다.]],
      },
      goal_next = {
         text = "주위의 공기가 또다시 악의에 찬 마법의 기운으로 무겁게 느껴진다.",
      },
      gotit = {
         synopsis = "[%o의 힘이 두 손을 타고 흐르는 것이 느껴진다.]",
         output = "text",
         text = [[%o을(를) 집어 들자, 그 힘이 두 손을 타고 흐르는 것이 느껴진다.
분명 손에 쥐고 있는데도 그것은 동시에 두 곳 이상에 존재하는 것만
같다.]],
      },
      guardtalk_after = {
         "“여기서 벌인 싸움은 정말 신났지. 적들의 피가 땅을 적셨다고!”",
         "“잊지 마라, 영광이란 적을 발밑에 짓밟는 것이다!”",
         "“무리를 무찔렀으니 다시 좋은 시절이 오겠지.”",
         "“%n을(를) 쓰러뜨려 우리 씨족에 큰 명예를 안겨 주었군.”",
         "“너는 %l의 훌륭한 후계자가 될 것이다.”",
      },
      guardtalk_before = {
         "“여기서 벌인 싸움은 정말 신났지. 적들의 피가 땅을 적셨다고!”",
         "“잊지 마라, 영광이란 적을 발밑에 짓밟는 것이다!”",
         "“무리가 온 뒤로는 약탈할 보물이 거의 없었지.”",
         "“무리는 수는 많지만 용기는 별로 없다.”",
         "“%lC은(는) 이상한 분이지만, 우리를 지키는 걸 도와주셨지.”",
      },
      hasamulet = {
         synopsis = "[“부적을 아스트랄계에 있는 %d의 제단으로 가져가 바쳐라.”]",
         output = "text",
         text = [[“놀라운 일이다, %p. 네가 결코 임무를 해내지 못할까 봐 걱정했는데,
이렇게 옌더의 부적을 손에 넣다니!

“네가 떠난 뒤로 나는 마법사들의 문헌을 쉬지 않고 연구했다.
스켈로스의 서에서 이런 구절을 찾았지:

    %d께서 한 아이를 세상에 보내시리라. 이 아이는 전투와
    마법의 시련으로 강해지리니, %d의 뜻이 그러하기 때문이다.
    %d의 아이는 태초에 창조주에게서 도둑맞은 옌더의 부적을
    되찾으리라 전해진다.

“이제 네가 부적을 가졌으니, %p, 그 책이 말하는 것은 바로 너인
듯하다.

    %d의 아이는 부적을 가지고 %d의 대신전이 있는
    아스트랄계로 떠나리라. 부적은 그곳 %dJ 제단 위에서
    %d께 바쳐지리라. 그리하여 그 아이는 모든 %cP의
    수호자로서 영원히 %d 곁에 서리라.

“내가 아는 것은 이것이 전부다, %p. 도움이 되기를 바란다.”]],
      },
      killed_nemesis = {
         synopsis = "[%nC이(가) 당신을 저주했지만, 압도적인 마법의 기운이 사라져 가는 것이 느껴진다.]",
         output = "text",
         text = [[%nC이(가) 땅에 쓰러지며 당신에게 마지막 저주를 내뱉는다. 이윽고
%nj 몸이 서서히 희미해지며 주위의 공기 속으로 흩어지는 듯하다.
공기 중의 압도적인 마법의 기운이 사라지기 시작했다는 것을 서서히
깨닫는다.]],
      },
      leader_first = {
         synopsis = "[“마침내 돌아왔구나. 네가 맡아야 할 위대한 임무가 있다.”]",
         output = "text",
         text = [[“아, %p. 마침내 돌아왔구나. 세상이 너의 도움을 절실히 필요로 한다.
네가 맡아야 할 위대한 임무가 있다.

“하지만 먼저, 네가 그런 도전을 감당할 준비가 되었는지 보아야겠다.”]],
      },
      leader_last = {
         synopsis = "[“너는 %d을(를) 배신했다. 머지않아 %n이(가) 우리를 멸할 것이다. 꺼져라!”]",
         output = "text",
         text = [[“흥! 너는 신들을 배신했다, %p. 너는 네가 갈망하던 영광을 결코 얻지
못할 것이다. 참된 길을 따르지 못한 탓에 그런 미래는 네게서 닫혀
버렸다.

“나는 힘닿는 데까지 이 사람들을 지키겠지만, 머지않아 %n이(가) 나를
꺾고 한때 너를 %s(이)라 부르던 모든 이들을 멸할 것이다. 이제
꺼져라!”]],
      },
      leader_next = {
         text = "“%p, 돌아왔구나. 이제 도전할 준비가 되었느냐?”",
      },
      leader_other = {
         text = "“또다시 내 앞에 섰구나, %p. 분명 준비를 마쳤겠지.”",
      },
      locate_first = {
         synopsis = "[%i을(를) 찾아냈다.]",
         output = "text",
         text = [[사막의 바람에 물 냄새가 실려 온다. %i을(를) 찾아냈다는 것을 알 수
있다.]],
      },
      locate_next = {
         text = "또다시 %i에 잠입할 기회가 왔다.",
      },
      nemesis_first = {
         synopsis = "[%nC은(는) %nh 자신이 많은 자를 죽였다고 떠벌린다. “죽을 준비를 해라, %c.”]",
         output = "text",
         text = [[“그래. 이게 그 삼류 마법사 %l이(가) %lj 심부름을 시키려고 보낸
녀석이군. 너보다 앞서 많은 자를 죽였다. 너로는 별 재미도 못
보겠군.

“죽을 준비를 해라, %c.”]],
      },
      nemesis_next = {
         text = "“이미 너에게 시간을 너무 많이 낭비했다. 이제 죽어라.”",
      },
      nemesis_other = {
         text = "“또 돌아왔구나, %c! 이제 죽을 준비는 되었느냐?”",
      },
      nemesis_wantsit = {
         text = [[“%o을(를) 되찾아 가겠다, 이 한심한 %ca 녀석아. 네 목숨도 함께.”]],
      },
      nexttime = {
         text = [[다시 한 번 %H에 가까워졌다. %l께서 기다리고 계실 것이다.]],
      },
      offeredit = {
         synopsis = "[%lC께서 %o을(를) 지키고, 승리를 거두면 돌아오라고 하신다.]",
         output = "text",
         text = [[%l께서 %o을(를) 보시고는 미소 지으며 말씀하신다:

    잘했다, %p. 너는 세상을 확실한 파멸에서 구해 냈다.
    그럼 이제 %o은(는) 어찌해야 하겠느냐?

    이 사람들은 용감하지만, %n이(가) 그랬듯 틀림없이
    그것을 감지할 다른 마법사들로부터 지켜 낼 수는 없다.

    %o을(를) 가지고 가거라, %p. 그것이 모험 중에
    너를 지켜 줄 것이고, 그것을 가장 잘 지킬 수 있는 것도
    너다. 너는 네가 아는 것보다 훨씬 큰 여정에 나서는 것이다.

    나를 기억하라, %p. 그리고 승리를 거두면 돌아오너라.
    그때 네가 해야 할 일을 일러 주마. 때가 되면 알게 될 것이다.]],
      },
      offeredit2 = {
         synopsis = "[“%o은(는) 네가 지녀라. %Z(으)로 돌아가 부적을 찾아라.”]",
         output = "text",
         text = [[%l께서 %o을(를) 경건하게 바라보시다가, 다시 당신을 보신다.

“이제 네가 그것의 수호자다. 부적을 다시 찾아 나설 때가 왔다. 너를
이곳에 데려온 마법 차원문 너머에서 %Z이(가) 너의 귀환을 기다리고
있다.”]],
      },
      othertime = {
         text = [[다시, 그리고 아마도 마지막으로 %H에 다가간다.]],
      },
      posthanks = {
         text = "“말해 보거라, %p. 위대한 여정은 순조로웠느냐?”",
      },
   },
   Cav = {
      assignquest = {
         synopsis = "[%n을(를) 찾아 쓰러뜨리고, %o을(를) 되찾아 가지고 돌아오라.]",
         output = "text",
         text = [[“이제 정말 준비가 되었구나, %p. 네 부족이 겪은 큰 고난의 이야기를
들려주마.

“네가 환시의 여정을 떠나고 얼마 지나지 않아, %n이(가) 우리에게
보낸 괴물들이 동굴을 침략했다.

“그녀 자신은 몸집이 너무 커서 우리를 공격할 수 없었지만, 그
하수인들이 그 뒤로 줄곧 우리를 괴롭혀 왔다. 처음 몇 차례의
공격에서 많은 이가 죽었고, %n의 하수인들은 %o을(를) 훔쳐 가는 데
성공했다. 그들은 그것을 %i(으)로 가져갔는데, 우리 %g 전사들 중
그곳에 갈 수 있었던 자는 아무도 없었다.

“너는 %i을(를) 찾아, 그 안에서 %n에게서 %o을(를) 빼앗아 와야 한다.
그녀는 손에 넣은 모든 보물을 지키듯 그것을 몹시 집착하며 지키고
있다. 하지만 그것만 있으면 우리 동굴을 다시 안전하게 만들 수 있다.

“부탁한다, %p. 우리를 위해 %o을(를) 되찾아 이곳으로 가져와 다오.”]],
      },
      badalign = {
         synopsis = "[“너는 더 이상 %a의 길을 따르지 않는다. 가서 스스로를 정화하라.”]",
         output = "text",
         text = [[“%pC! 너는 내 가르침에서 벗어났다. 너는 더 이상 마땅히 그래야 하는
대로 %a의 길을 따르지 않는다. 너를 이 동굴에서 내쫓으니, 나가서
스스로를 정화하라. 그러면 이 임무를 해낼 수 있을지도 모른다.”]],
      },
      badlevel = {
         synopsis = "[“%rA(으)로서는 경험이 너무 부족하다. 더 성장하면 돌아오라.”]",
         output = "text",
         text = [[“아아, %p. 너는 아직 내가 맡기려는 이토록 어려운 임무에 나서기엔
경험이 부족하다.

“%rA(으)로서는 %i을(를) 찾는 데 필요한 시련조차 견뎌 낼 수 없을
것이다. %n 본인과 맞서는 것은 말할 것도 없고.

“모험을 더 하거라. 그러면 필요한 기술을 익히게 될 것이다. %d께서
그리 정하셨다.”]],
      },
      discourage = {
         "“너는 약하다, %c. 모든 용의 어머니에게는 상대도 안 된다.”",
         "“배가 고프구나, %r. 너는 괜찮은 전채 요리로 보이는군!”",
         "“나와 점심이나 같이 할까? 주요리는 너다, %c.”",
         "“%o이(가) 있는 한 나는 무적이다! 너는 성공할 수 없다.”",
         "“네 스승 %l조차 실패했다. 너 따위는 두렵지 않다.”",
         "“너는 여기서 죽는다, %c. %rA 따위가 나를 쓰러뜨릴 수는 없다.”",
         "“너 같은 일개 %r 따위가 %n의 힘에 도전한다고? 하!”",
         "“나는 모든 용의 어머니다! 너는 나를 쓰러뜨릴 수 없다.”",
         "“내 발톱은 지금 날카롭다. 너를 갈기갈기 찢어 주마!”",
         "“%d은(는) 너를 버렸다, %c. 이곳은 나의 영역이다.”",
      },
      encourage = {
         "“%nC은(는) 자신의 브레스 공격에 면역이다. 그녀가 쓰지 않는 마법을 그녀에게 써야 한다.”",
         "“%n을(를) 만나거든 %d께 도움을 청하라.”",
         "“%ns 안쪽 성소에서는 숨을 곳이 없을 것이다.”",
         "“%n에게 맞설 때 가장 좋은 방법은 계속 움직이는 것이다.”",
         "“%ns 소굴에 있는 엄청난 보물에 정신을 팔지 마라. %o에만 집중하라.”",
         "“%oC은(는) %n이(가) 진정으로 두려워하는 유일한 물건이다.”",
         "“%ns 덩치에 속지 마라. 그녀는 빠르고, 마법을 쓴다는 소문도 있다.”",
         "“%gP 한 무리를 함께 보내고 싶지만, 우리를 지키는 데 모든 힘이 필요하다.”",
         "“기억하라, 언제나 %a 성향을 지켜라. 그것이 너의 힘이다.”",
         "“반사의 부적만 있었더라면 이런 일은 일어나지 않았을 텐데.”",
      },
      firsttime = {
         synopsis = "[%H에 돌아왔지만, 이곳에 무언가 잘못된 일이 있다.]",
         output = "text",
         text = [[환시의 여정을 떠날 때 %l께서 보여 주셨던, 어렴풋이 낯익은 계단을
따라 내려간다.

%H에 돌아왔지만, 이곳에 무언가 잘못된 것 같다. 바깥쪽 동굴에서 늘
피어오르던 연기와 타오르던 불빛이 보이지 않고, 눅눅한 공기에는
불안한 정적만이 감돈다.]],
      },
      goal_first = {
         synopsis = "[커다란 동굴에 들어섰다. %nC이(가) 이곳에 있다.]",
         output = "text",
         text = [[당신은 커다란 동굴 안에 서 있다. 벽은 매끈하게 다듬어져 있지만,
불에 그을린 흔적이 남아 있다.

바닥에는 뼈가 널려 있고, 사방에 물건들이 흩어져 있다. 공기는 유황
연기의 악취로 숨이 막힐 듯하다.

%nC의 모습이 똑똑히 보이지만, %nh 잠들어 있는 것 같다.]],
      },
      goal_next = {
         text = "다시 한 번 %n의 소굴에 와 있다.",
      },
      gotit = {
         synopsis = "[%oC이(가) 당신을 힘으로 가득 채운다.]",
         output = "text",
         text = [[%o을(를) 집어 들자 처음에는 무겁게 느껴지지만, 쥐고 있으니 두 팔에
힘이 흘러든다.

갑자기 온몸에 힘이 넘쳐, 그 무엇도 앞길을 가로막을 수 없을 것만
같다.]],
      },
      guardtalk_after = {
         "“비가 다시 내리고 땅이 다시 푸르러지고 있다.”",
         "“평화가 돌아왔다. %d께 감사드리자!”",
         "“돌아온 걸 환영한다! %o은(는) 찾았나?”",
         "“그래, %p. %n와(과) 싸운 이야기 좀 들려줘.”",
         "“%lC께서는 연로하시다. 그분이 승천하신 뒤엔 네가 우리를 이끌어 줄지도 모르겠군.”",
      },
      guardtalk_before = {
         "“거인들이 바깥 세상으로 나가는 길을 막아 버린 뒤로 식량을 제대로 모으지 못하고 있다.”",
         "“%n이(가) 하수인들을 보낸 뒤로 우리는 쉬지 않고 싸우고 있다.”",
         "“네 환시의 여정이 성공적이었다고 들었다. 정말인가?”",
         "“그래, 말해 봐, %p. 그동안 어땠어?”",
         "“%lC께서는 연로하시다. 그분이 승천하신 뒤 누가 우리를 이끌지 모르겠다.”",
      },
      hasamulet = {
         synopsis = "[“부적을 아스트랄계에 있는 %d의 제단으로 가져가 바쳐라.”]",
         output = "text",
         text = [[“성공했구나, %p.

“이제 옌더의 부적이 네 것이 되었으니, 네가 해야 할 일은 이렇다.

“위로 올라가 바깥 공기 속으로 나가라. 그러면 네가 지닌 부적이 너를
아스트랄계로 데려갈 것이다. 그곳에서 %d의 대신전이 우리 세상
전체에 영향을 미치고 있다.

“제단에 부적을 바쳐라. 그리하면 %d께서 지고하신 분이 되리라!”]],
      },
      killed_nemesis = {
         text = [[%nC이(가) 여러 개의 머리를 마구 휘두르며 땅으로 쓰러진다. 그녀가
죽어 가자, 그 주위로 유독한 연기가 뭉게뭉게 피어오른다.]],
      },
      leader_first = {
         synopsis = "[“돌아왔구나. 우리는 너의 도움이 절실하다.”]",
         output = "text",
         text = [[“환시의 여정에서 돌아왔구나, %p. %d께 감사드린다.

“우리는 너의 도움이 절실하다, 내 %S아.

“하지만 먼저, 내가 맡기려는 임무를 네가 감당할 수 있는지
보아야겠다.”]],
      },
      leader_last = {
         synopsis = "[“너는 %L의 길을 배신했다. 꺼져라!”]",
         output = "text",
         text = [[“%pC! 네가 우리의 운명을 결정지었다. 너는 스스로를 바로잡지 못하는
것 같으니, 너를 대신할 다른 자를 골라야겠다.

“%H에서 꺼져라! 너는 참된 %L의 길 대신 %C의 길을 택해 우리를
배신했다.

“우리 눈에 너는 더 이상 살아 있지 않다.”]],
      },
      leader_next = {
         text = "“또다시 돌아왔구나, %p. 이제 준비가 되었는지 보자.”",
      },
      leader_other = {
         text = "“아, %p. 마침내 준비가 되었느냐?”",
      },
      locate_first = {
         synopsis = "[커다란 발톱 자국이 많이 %x. 썩은 고기 냄새가 나고, 뼈가 눈에 띈다.]",
         output = "text",
         text = [[땅바닥에 커다란 발톱 자국이 많이 %x. 앞쪽의 굴은 지금까지 가 본
어느 동굴보다도 크다.

안쪽에서 썩은 고기 냄새가 풍겨 오고, 굴 양옆에는 뼈가 널려 있다.]],
      },
      locate_next = {
         text = "다시 한 번 %i에 다가간다.",
      },
      nemesis_first = {
         synopsis = "[%nC이(가) 당신을 잡아먹겠다고 위협한다.]",
         output = "text",
         text = [[“그래, %l의 추종자여. %n의 소굴에 쳐들어오겠다는 거냐. 이 아래에는
내 먹이만 들어올 수 있다. 잡아먹힐 준비를 해라!”]],
      },
      nemesis_next = {
         text = [[“그래, 또 나와 맞서는구나, %c. 지금껏 내게서 도망친 자는 아무도
없었다. 이제 너를 죽여 주마.”]],
      },
      nemesis_other = {
         text = "“점점 성가시게 구는구나, %c. 죽을 준비를 해라.”",
      },
      nemesis_wantsit = {
         text = "“네게서 %o을(를) 빼앗겠다, %c. 너는 죽는다.”",
      },
      nexttime = {
         text = "다시 한 번 %H에 돌아왔다.",
      },
      offeredit = {
         synopsis = "[“%o을(를) 가지고 가거라. 옌더의 부적을 찾는 데 도움이 될 것이다.”]",
         output = "text",
         text = [[%lC께서 당신이 지닌 %o을(를) 보시고는 미소 지으며 말씀하신다:

    해냈구나! 우리는 살았다. 하지만 %o은(는) 언제까지나
    그것을 차지하려는 %C 세력의 표적이 될까 두렵구나.

    더 이상의 화를 막기 위해, %p, 네가 %o을(를)
    가지고 가 주었으면 한다. 옌더의 부적을 찾는 데 도움이 될
    것이다.]],
      },
      offeredit2 = {
         synopsis = "[“이제 네가 %o의 수호자다. %Z(으)로 돌아가 부적을 찾아라.]",
         output = "text",
         text = [[%l께서 잠시 자랑스럽게 %o을(를) 쥐어 보시고는 당신을 바라보신다.

“이제 네가 그것의 수호자다. 부적을 다시 찾아 나설 때가 왔다. 너를
이곳에 데려온 마법 차원문 너머에서 %Z이(가) 너의 귀환을 기다리고
있다.”]],
      },
      othertime = {
         text = [[어쩐지 이번이 %H에 들어오는 마지막일지도 모른다는 생각이 든다.]],
      },
      posthanks = {
         text = [[“%pC! 돌아온 걸 환영한다. %d을(를) 위해 부적을 되찾는 여정은
어떠하냐?”]],
      },
   },
   Hea = {
      assignquest = {
         synopsis = "[%i(으)로 가서 %n에게서 %o을(를) 되찾아라.]",
         output = "text",
         text = [[처음으로 %ls 얼굴에 미소가 떠오르는 것이 느껴진다.

    “자네는 이 임무를 위해 우리가 가르칠 수 있는 것을 정말로
    모두 익혔군. 내가 아는 증상을 말해 줄 테니, 자네가 치료법을
    찾아 주기를 바라네.

    “얼마 전, 저 무시무시한 %nt은(는) 신들에게 속아 %nh %o(으)로
    노화를 고치는 방법을 찾을 수 있다고 믿게 되었네. 생각해
    보게, 영원한 젊음이라니! 하지만 %nj 건강은 %ni 주위 사람들의
    생명력을 빨아들여 얻는 것이라네.

    “그는 %nj 주변의 건강한 사람들을 모두 써 버렸고, 이제 %nh
    우리 세상으로 %nj 영향력을 넓히려 하고 있네. 자네는 %ni에게서
    %o을(를) 되찾아 그 주문을 깨뜨려야 하네.

    “늪을 지나 %i(으)로 가서, 그곳에서 길을 따라 %ns 섬 소굴로
    가야 하네. 조심하게.”]],
      },
      badalign = {
         synopsis = "[더 %a 성향이 되면 돌아오게.]",
         output = "text",
         text = [[“자네는 이로운 치료법을 많이 배웠지만, 어떤 병에 어떤 약을 써야
하는지도 알아야 하네. 그래서 %ds 가르침이 자네 수련의 일부인 걸세.

“자네 자신을 치유하거든 우리에게 돌아오게.”]],
      },
      badlevel = {
         synopsis = "[자네는 경험이 너무 부족하네. %Ra이(가) 되면 돌아오게.]",
         output = "text",
         text = [[“아아, %p. 자네는 아직 이런 임무의 시련을 감당하기엔 경험이
부족하네. 내가 떳떳한 마음으로 자네를 이 임무에 보내려면, 자네는
식물학과 연금술, 수의술의 지식을 활용할 수 있어야 하네.

“%Ra의 카두케우스를 달게 되거든 돌아오게.”]],
      },
      discourage = {
         "“너에게 %o을(를) 쓰게 하느니 마법사에게 메스를 쥐여 주는 게 낫겠다!”",
         "“%lj %gP에게 둘러싸인 %l조차 내가 칠 수 있었는데, 여기 혼자 있는 너에게 무슨 짓을 할 수 있을지 생각해 봐라.”",
         "“내 %Rp을 시켜 네 재로 약을 만들게 하마.”",
         "“우리가 말하는 지금도 하데스가 네 환자들을 모아 너와 함께하게 하고 있다.”",
         "“너를 끝장낸 다음엔 %l도 없애 주마.”",
         "“이곳을 떠나고 싶다면 나를 죽여야 할 것이다.”",
         "“네 머리를 내 카두케우스에 꿰어 모두에게 보여 주마.”",
         "“네 자루 속 어떤 약재로도 나라는 병은 못 고친다!”",
         "“너무 무리해서 싸우지 마라. 나는 약해진 영혼이 아니라 튼튼한 영혼을 원한다!”",
         "“수의사 공부에서 그만뒀어야 했다.”",
      },
      encourage = {
         "“기억하게, %p. 수술 전에는 반드시 손을 씻게.”",
         "“%nC은(는) %nj 진정한 마법이 없네. %nh의 약점은 바로 그것이지.”",
         "“%d께 충실했다면 %o의 힘을 끌어낼 수 있을 걸세.”",
         "“해독제를 챙겨 가게.”",
         "“이것을 기억하게. %n은(는) %o의 힘을 비틀어 치유가 아니라 해를 끼치는 데 쓸 수 있네.”",
         "“케이론을 부르러 사람을 보냈지만, 너무 늦게 올까 걱정이네.”",
         "“자네가 돌아올 때쯤이면 뱀들이 다시 허물을 벗기 시작할지도 모르지.”",
         "“이러는 사이에도 역병이 악화되고 있네. 서두르게, %p!”",
         "“%n은(는) 이 땅에 여러 번 화를 불러왔네. 이제 %nh 일으킨 질병처럼 %nh 또한 뿌리 뽑을 때가 되었네.”",
         "“%n은(는) 눈이 하나뿐이니 눈멀게 하기 쉬울 걸세. 이것을 기억하게.”",
      },
      firsttime = {
         synopsis = "[%H에 돌아왔다. %l께 가 봐야 한다.]",
         output = "text",
         text = [[어떤 마법이 당신을 %H(으)로 다시 데려온 것일까? 새로 피운 화장용
장작더미의 냄새가, 이곳에서 행해지던 치유의 힘에 무언가 문제가
생겼음을 알려 준다.

약초 정원을 돌보는 약초꾼은 아무도 없고, 치료를 받으러 오던 평범한
사람들은 다 어디로 갔단 말인가?

서둘러 학원으로, %ls 진료소로 가서 당신이 없는 사이에 무슨 일이
있었는지 알아봐야 한다.]],
      },
      goal_first = {
         synopsis = "[%n의 소굴에 이르렀다. %ni에게서 %o을(를) 빼앗아라.]",
         output = "text",
         text = [[악명 높은 %n의 섬이 눈앞에 보인다. %l의 말씀조차 이것에 대비하게
해 주지는 못했다.

귀를 찌르는 병자들의 비명에 마음을 다잡고, 당신은 임무를 서두른다.
%o이(가) 있으면 돌아가는 길에 그들을 고칠 수 있을지도 모르지만,
지금은 아니다.]],
      },
      goal_next = {
         text = "다시 한 번 멀리 %n의 섬이 %x.",
      },
      gotit = {
         synopsis = "[%o의 치유의 힘이 느껴진다. 이것을 %l께 돌려드려야 한다.]",
         output = "text",
         text = [[%o을(를) 집어 들자, 그 치유의 힘이 영혼을 따뜻하게 감싸기 시작하는
것이 느껴진다. 당신은 그것을 정당한 주인에게서 빼앗아 간 제우스를
저주하지만, 적어도 %l께서 다시 그것을 잘 쓰실 수 있기를 바란다.]],
      },
      guardtalk_after = {
         "“거머리의 치료적 활용에 관한 새 논문 읽어 봤어?”",
         "“방패에 빨간 카두케우스를 그려 놓으면 괴물들이 안 때릴 거야.”",
         "“기분은 어때? 피를 좀 뽑으면 기운이 날지도 몰라.”",
         "“병이 나쁜 체액이 아니라 눈에 보이지 않는 미생물 때문에 생긴다는 그 황당한 새 이론 들어 봤어?”",
         "“%o을(를) 가져왔구나. 이제 이 역병을 고칠 수 있겠어!”",
      },
      guardtalk_before = {
         "“거머리의 치료적 활용에 관한 새 논문 읽어 봤어?”",
         "“방패에 빨간 카두케우스를 그려 놓으면 괴물들이 안 때릴 거야.”",
         "“글씨를 너무 알아보기 쉽게 써서 한 계급 강등당하게 생겼어.”",
         "“%l께서도 케이론을 고치지 못하셨다고 들었어.”",
         "“%n이(가) %nj 연금술사와 %o(으)로 게헨놈에 ‘감기’라는 새 병을 퍼뜨린 것 같아.”",
      },
      hasamulet = {
         synopsis = "[“부적을 되찾았군. 아스트랄계로 가서 그것을 %d께 돌려드리게.”]",
         output = "text",
         text = [[“아, 부적을 되찾았군, %p. 잘했네!

“이제 자네는 원소계를 지나 아스트랄계로 가서, 그곳에서 부적을 %d께
돌려드려야 한다는 것을 알아야 하네. 가게. 우리의 기도가 자네 등
뒤의 순풍이 되기를.”]],
      },
      killed_nemesis = {
         synopsis = "[%nC이(가) 당신을 저주하고, %nh은(는) 숨을 거둔다.]",
         output = "text",
         text = [[만신창이가 된 %n의 몸이 바닥에 쓰러지며 헐떡이듯 마지막 저주를
내뱉는다:

    “네가 나를 쓰러뜨렸구나, %p. 하지만 반드시 복수하겠다.
    어떻게 할지는 말하지 않겠지만, 이 저주는 암처럼
    너를 따라다닐 것이다.”

그 말과 함께 %n은(는) 숨을 거둔다.]],
      },
      leader_first = {
         synopsis = "[%l께서는 %n와(과)의 싸움으로 쇠약해지셨다. %lH 당신을 진찰하고 싶어 하신다.]",
         output = "text",
         text = [[%l께서 힘겹게 %lj 고개를 들어 당신을 바라보신다.

“다시 보니 반갑네, %p. 자네 눈에 걱정이 어려 있는 게 보이지만, 내
걱정은 말게. 아직 하데스에게 갈 때는 아니니. %n을(를) 막느라
우리의 치유의 힘을 대부분 소진했네. 우리의 일을 이어 가려면 자네의
새로운 힘이 필요하네.

“가까이 오게. 자네에게 손을 얹어, 이 임무를 해낼 기술을 갖추었는지
살펴보겠네.”]],
      },
      leader_last = {
         synopsis = "[당신은 치유사로서 실패했다.]",
         output = "text",
         text = [[“자네는 우리를 실망시켰네, %p. 자네는 돌팔이야! 사기꾼이라고!

“자네가 또다시 아무것도 모르는 사람들에게 의술을 펼친다는 소식을
들으면 하데스가 무척 기뻐하겠군.”]],
      },
      leader_next = {
         text = [[“또 내게 돌아왔군, %p. 자네가 돌아올 때마다 이 땅의 늑막염과 온갖
병이 자네를 감염시키기 시작하는 것이 느껴지네. 자네가 나쁜 체액의
희생양이 되기 전에 임무를 맡을 준비가 되기를 %d께 바라고
기도하세.”]],
      },
      leader_other = {
         text = [[“케이론도 쓰러지고, 헤르메스도 쓰러졌네. 자네 임무가 얼마나
중요한지 깨닫게 하려면 또 무슨 말을 해야 하겠나! 이번에는 준비를
하고 왔기를 바라네.”]],
      },
      locate_first = {
         synopsis = "[%i에 이르렀지만, 모든 것이 평온하지는 않다.]",
         output = "text",
         text = [[%i의 입구 앞에 섰다. 건물 안에서 이상하게 긁는 소리가 들려온다.

주위의 질척한 땅에서는 질병의 악취가 풍기는 것 같다.]],
      },
      locate_next = {
         text = "다시 한 번 %i의 입구 앞에 섰다.",
      },
      nemesis_first = {
         synopsis = "[“네 목숨을 빼앗은 뒤에 %l을(를) 쓰러뜨리겠다.”]",
         output = "text",
         text = [[“너를 보낸 건 그들의 실수다, %p.

“네 젊음을 내 것에 더하면, %l을(를) 쓰러뜨리기가 더 쉬워지겠지.”]],
      },
      nemesis_next = {
         text = "“네 환자들과 달리 너는 계속 돌아오는구나, %p!”",
      },
      nemesis_other = {
         text = "“어떤 걸로 해 줄까, %p? 종기, 늑막염, 아니면 경련?”",
      },
      nemesis_wantsit = {
         text = [[“%o은(는) 돌려받겠다, %r. 너는 살아서 이곳을 빠져나가지 못한다.”]],
      },
      nexttime = {
         text = [[지난번 경험으로 이곳에 오리라는 것은 예상했지만, 상황이 이렇게까지
나빠졌을 줄은 정말 몰랐다. 이번에는 반드시 성공해야 한다.]],
      },
      offeredit = {
         synopsis = "[%l께서 %o에 손을 대시고 %lj %gP에게도 그리하게 하신 뒤, 그것을 가지고 가라고 하신다.]",
         output = "text",
         text = [[%l께서 %o을(를) 보시자마자 %lh %lj %gP을 불러 모으신다.

%l께서 조심스럽게 손을 뻗어 %o에 손을 대신다. 그분은 모인 이들
모두에게 똑같이 하라고 이르신다. 모두가 마치자 %lh 당신에게
말씀하신다.

    “이제 힘을 되찾았으니 이 역병을 물리칠 수 있네. 자네는
    %o을(를) 가지고 가서, 다음에 가게 될 세상들에도 생기를
    되찾아 주어야 하네. 자네가 케이론을 타고 여정의 끝까지 갈
    수 있다면 좋겠지만, 치료법을 퍼뜨리려면 그가 필요하다네.
    이제 가서 여정을 계속하게.”]],
      },
      offeredit2 = {
         synopsis = "[%l께서 %o을(를) 간직하고 %Z(으)로 돌아가 부적을 찾으라고 하신다.]",
         output = "text",
         text = [[%l께서 당신을 바라보시며 조심스럽게 %o을(를) 다루신다.

“이제 자네가 그것의 수호자일세. 부적을 다시 찾아 나설 때가 왔네.
자네를 이곳에 데려온 마법 차원문 너머에서 %Z이(가) 자네의 귀환을
기다리고 있네.”]],
      },
      othertime = {
         text = [[다시 멀리 %H이(가) %x.

죽음과 질병의 냄새가 공기 중에 가득하다. %Ra이(가) 아니더라도
%n이(가) 승리를 눈앞에 두고 있다는 것쯤은 알 수 있다.]],
      },
      posthanks = {
         text = [[“또 우리에게 돌아왔군, %p. 자네가 없는 동안 우리는 잘 지냈다네,
그렇지? 부적을 찾는 여정은 어떠한가?”]],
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
