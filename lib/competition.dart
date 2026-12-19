import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CompetitionHome extends StatelessWidget {
 const CompetitionHome({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('مسابقات FILTER')),body:ListView(padding:const EdgeInsets.all(16),children:[
 const Card(child:Padding(padding:EdgeInsets.all(14),child:Text('حالت آزمایشی روی همین دستگاه؛ گروه‌بندی ۱۰۰ نفره و صعود ۱۰ نفر برتر پس از اتصال سرور آنلاین فعال می‌شود.'))),
 const Text('مرحله دوم: پاسخ اشتباه ۱۰۰ تا ۲۰۰ امتیاز مثبت بر اساس سرعت؛ پاسخ درست و بی‌پاسخی صفر.',textAlign:TextAlign.center),
 _stage(context,1,'مرحله اول','۱۰ سؤال • ۲۰ ثانیه'),_stage(context,2,'مرحله دوم','۱۰ سؤال دوگزینه‌ای • ۱۰ ثانیه'),_stage(context,3,'مرحله سوم','۲۰ سؤال دشوار • ۵ ثانیه')
 ]));
 Widget _stage(BuildContext context,int n,String title,String desc)=>Card(child:ListTile(leading:CircleAvatar(child:Text('$n')),title:Text(title),subtitle:Text(desc),trailing:const Icon(Icons.play_arrow),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CompetitionPlay(stage:n)))));
}
class _Question {const _Question(this.text,this.answer,this.options);final String text;final int answer;final List<int> options;}
class CompetitionPlay extends StatefulWidget {const CompetitionPlay({super.key,required this.stage});final int stage;@override State<CompetitionPlay> createState()=>_CompetitionPlayState();}
class _CompetitionPlayState extends State<CompetitionPlay>{
 final Random r=Random();Timer? timer;int index=0,left=0,score=0,correct=0,wrong=0;bool answered=false,finished=false;_Question? q;int? selected;
 int get count=>stageCount;int get stageCount=>widget.stage==3?20:10;int get seconds=>widget.stage==1?20:widget.stage==2?10:5;
 @override void initState(){super.initState();nextQuestion();}@override void dispose(){timer?.cancel();super.dispose();}
 _Question makeQuestion(){final hard=widget.stage==3;final maxN=hard?100:widget.stage==1?20:40;final a=r.nextInt(maxN)+1,b=r.nextInt(maxN)+1;final ops=hard?['+','-','×','÷']:['+','-','×'];final op=ops[r.nextInt(ops.length)];late int x,y,ans;if(op=='÷'){y=r.nextInt(12)+2;ans=r.nextInt(20)+2;x=y*ans;}else{x=a;y=b;if(op=='-'&&y>x){final t=x;x=y;y=t;}ans=op=='+'?x+y:op=='-'?x-y:x*y;}final opts=<int>{ans};final spread=max(8,ans.abs()~/2+5);while(opts.length<(widget.stage==2?2:4)){opts.add(max(0,ans+r.nextInt(spread*2+1)-spread));}return _Question('$x $op $y = ؟',ans,opts.toList()..shuffle(r));}
 void nextQuestion(){timer?.cancel();if(index>=count){finish();return;}setState((){q=makeQuestion();index++;left=seconds;answered=false;selected=null;});timer=Timer.periodic(const Duration(seconds:1),(t){if(!mounted||answered||finished){t.cancel();return;}if(left<=1){t.cancel();answer(null);}else{setState(()=>left--);}});}
 void answer(int? value){if(answered||q==null||finished)return;timer?.cancel();final ok=value==q!.answer;final elapsed=seconds-left;final remaining=max(0,left);int delta=0;
 if(widget.stage==2){if(!ok&&value!=null)delta=200-((elapsed*100)~/seconds);}
 else if(widget.stage==3){delta=ok?100+((remaining*100)~/seconds):-400;}
 else if(ok){delta=100+((left*100)~/seconds);}
 setState((){answered=true;selected=value;score+=delta;if(ok){correct++;}else{wrong++;}});
 if(index==count){Future.delayed(const Duration(milliseconds:700),(){if(mounted)finish();});}
 }
 Future<void> finish()async{if(finished)return;timer?.cancel();setState(()=>finished=true);final p=await SharedPreferences.getInstance();final k='filter_stage_${widget.stage}_best';await p.setInt(k,max(p.getInt(k)??0,score));}
 @override Widget build(BuildContext context){if(finished)return Scaffold(appBar:AppBar(title:Text('نتیجه مرحله '+widget.stage.toString())),body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.emoji_events,size:70,color:Colors.amber),Text('امتیاز: '+score.toString(),style:const TextStyle(fontSize:24)),Text('درست: $correct  |  غلط/بی‌پاسخ: $wrong'),FilledButton(onPressed:()=>Navigator.pop(context,score),child:const Text('بازگشت'))])));
 final question=q!;return Scaffold(appBar:AppBar(title:Text('مرحله '+widget.stage.toString()),automaticallyImplyLeading:false,actions:[IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),body:SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(children:[
 Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('سؤال $index از $count'),Text('امتیاز $score')]),LinearProgressIndicator(value:left/seconds,minHeight:8),Text('$left ثانیه'),const Spacer(),
 Card(child:Padding(padding:const EdgeInsets.all(25),child:SizedBox(width:double.infinity,child:Text(question.text,textAlign:TextAlign.center,textDirection:TextDirection.rtl,style:const TextStyle(fontSize:32,fontWeight:FontWeight.bold))))),
 if(widget.stage==2)const Text('پاسخ اشتباه امتیاز می‌گیرد؛ پاسخ درست یا بی‌پاسخی صفر است.'),
 if(widget.stage==3)const Text('پاسخ غلط یا بی‌پاسخ: ۴۰۰ امتیاز منفی.'),
 GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:2,mainAxisSpacing:8,crossAxisSpacing:8,children:question.options.map((v)=>FilledButton.tonal(onPressed:answered?null:()=>answer(v),child:Text(v.toString(),style:const TextStyle(fontSize:22)))).toList()),
 if(answered)Text('پاسخ صحیح: '+question.answer.toString()),const Spacer(),if(answered&&index<count)FilledButton(onPressed:nextQuestion,child:const Text('سؤال بعدی'))
 ]))));}
}
