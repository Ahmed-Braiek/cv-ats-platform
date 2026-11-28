import 'dart:async';
import 'package:flutter/material.dart';

import '../../ui/ats_design.dart';
import 'analysis_api.dart';
import 'analysis_report_screen.dart';

class AnalysisStatusScreen extends StatefulWidget{
  const AnalysisStatusScreen({super.key,required this.analysisId});
  final String analysisId;
  @override State<AnalysisStatusScreen> createState()=>_AnalysisStatusScreenState();
}
class _AnalysisStatusScreenState extends State<AnalysisStatusScreen>{
  Timer? timer;
  Map<String,dynamic>? payload;
  String? error;
  bool refreshing=false,restarting=false;
  bool _nonCvDialogShown=false;
  static const phases=[
    ('queued','Document received','Your CV and job posting are stored privately.',Icons.lock_outline_rounded),
    ('extracting','Reading the CV','Extracting experiences, projects, education and readable text.',Icons.document_scanner_outlined),
    ('parsing_job','Understanding the vacancy','Identifying explicit job requirements and qualifications.',Icons.work_outline_rounded),
    ('scoring','Checking the evidence','Comparing direct and transferable skills with real CV evidence.',Icons.fact_check_outlined),
    ('recommending','Preparing next steps','Organizing precise improvements and transparent scores.',Icons.auto_awesome_outlined),
  ];
  static const current={
    'queued':0,'extracting':1,'parsing_job':2,'scoring':3,
    'recommending':4,'completed':5,
  };
  @override void initState(){
    super.initState();
    _refresh();
    timer=Timer.periodic(const Duration(seconds:5),(_)=>_refresh());
  }
  @override void dispose(){timer?.cancel();super.dispose();}
  String _diagnostic(String? code){
    switch(code){
      case 'not_a_cv':
        return 'This file does not appear to be a CV or résumé. Please upload your CV as a PDF, DOCX, or an image of your CV. This file was not analysed and no analysis credit was used.';
      case 'cv_evidence_insufficient':
      case 'invalid_cv_json':
      case 'empty_docx':
        return 'The CV text could not be read reliably. Try a text-based PDF or DOCX.';
      case 'job_requirements_not_grounded':
      case 'invalid_job_json':
      case 'no_job_requirements':
        return 'The job requirements could not be verified. Use the complete vacancy text.';
      case 'rate_limited':
        return 'Google Gemini is rate-limiting this project. Please retry later; this failure does not consume an analysis credit.';
      case 'gemini_unavailable':
        return 'Google Gemini could not complete the request. The service may be unavailable; this failure does not consume an analysis credit.';
      case 'gemini_model_unavailable':
        return 'The configured Gemini models are not available to this Google project. Ask an administrator to check model access. This failure does not consume an analysis credit.';
      case 'gemini_config_error':
      case 'gemini_not_configured':
        return 'The AI service needs valid API-key or model configuration. Contact an administrator; this failure does not consume an analysis credit.';
      case 'gemini_dispatch_unavailable':
        return 'The AI request could not be routed securely. Contact an administrator; this failure does not consume an analysis credit.';
      case 'result_save_failed':
        return 'The report could not be saved securely. Please submit a new analysis.';
      default:
        return 'The analysis could not finish. Review your input and try again.';
    }
  }
  Future<void> _refresh()async{
    if(refreshing)return;
    refreshing=true;
    try{
      final data=await AnalysisApi.results(widget.analysisId);
      if(!mounted)return;
      setState((){payload=data;error=null;});
      final analysis=data['analysis'] as Map<String,dynamic>?;
      final status=analysis?['status'] as String?;
      final isNonCv=status=='failed' && analysis?['failure_code']=='not_a_cv';
      if(isNonCv && !_nonCvDialogShown){
        _nonCvDialogShown=true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if(mounted) _showNonCvDialog();
        });
      }
      if(data['ready']==true||['failed','cancelled','expired'].contains(status)){
        timer?.cancel();
      }
    }catch(_){
      if(mounted)setState(()=>error='Could not refresh the status. Check your connection.');
    }finally{refreshing=false;}
  }
  Future<void> _start()async{
    if(restarting)return;
    setState(()=>restarting=true);
    try {
      final started=await AnalysisApi.startProcessing(widget.analysisId);
      if(!mounted)return;
      setState((){
        error=started?null:'The processor did not accept this job. '
          'Check its configuration or contact an administrator.';
      });
      if(started)await _refresh();
    } catch (_) {
      if(mounted)setState(()=>error=
        'Could not contact the processor. Check your connection and retry.');
    } finally {
      if(mounted)setState(()=>restarting=false);
    }
  }
  void _showNonCvDialog(){
    final colors=Theme.of(context).colorScheme;
    showDialog<void>(
      context:context,
      barrierDismissible:true,
      builder:(dialogContext)=>Dialog(
        insetPadding:const EdgeInsets.symmetric(horizontal:24,vertical:24),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(26)),
        child:ConstrainedBox(
          constraints:const BoxConstraints(maxWidth:430),
          child:Padding(
            padding:const EdgeInsets.fromLTRB(24,28,24,22),
            child:Column(
              mainAxisSize:MainAxisSize.min,
              children:[
                Container(
                  width:72,height:72,
                  decoration:BoxDecoration(
                    color:colors.errorContainer,
                    shape:BoxShape.circle,
                  ),
                  child:Icon(Icons.description_outlined,
                    size:34,color:colors.onErrorContainer),
                ),
                const SizedBox(height:19),
                Text('Please upload a CV or résumé',
                  textAlign:TextAlign.center,
                  style:Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight:FontWeight.w900,
                    letterSpacing:-.35,
                  )),
                const SizedBox(height:11),
                Text(
                  'The file you selected does not appear to be a CV. '
                  'Please choose your résumé as a PDF, DOCX, or image of your CV, '
                  'then try again.',
                  textAlign:TextAlign.center,
                  style:Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height:1.55,
                    color:colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height:16),
                Container(
                  width:double.infinity,
                  padding:const EdgeInsets.symmetric(horizontal:13,vertical:11),
                  decoration:BoxDecoration(
                    color:colors.surfaceContainerHighest.withValues(alpha:.65),
                    borderRadius:BorderRadius.circular(13),
                  ),
                  child:const Row(
                    crossAxisAlignment:CrossAxisAlignment.start,
                    children:[
                      Icon(Icons.info_outline_rounded,size:18),
                      SizedBox(width:9),
                      Expanded(child:Text(
                        'Your file was not analysed and no analysis credit was used.',
                        style:TextStyle(fontSize:12,height:1.45),
                      )),
                    ],
                  ),
                ),
                const SizedBox(height:22),
                SizedBox(
                  width:double.infinity,
                  child:FilledButton.icon(
                    onPressed:(){
                      Navigator.of(dialogContext).pop();
                      if(mounted) Navigator.of(context).pop();
                    },
                    icon:const Icon(Icons.replay_rounded),
                    label:const Text('Analyse again'),
                    style:FilledButton.styleFrom(
                      padding:const EdgeInsets.symmetric(vertical:15),
                      shape:RoundedRectangleBorder(
                        borderRadius:BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height:5),
                TextButton(
                  onPressed:()=>Navigator.of(dialogContext).pop(),
                  child:const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override Widget build(BuildContext context){
    if(payload?['ready']==true)return AnalysisReportScreen(payload:payload!);
    if(payload==null&&error!=null){
      return AtsPage(title:'CV analysis',child:AtsEmptyState(
        icon:Icons.wifi_off_rounded,
        title:'We could not reach your analysis',
        description:'Your request has not been lost. Check your connection '
          'and retry loading its current processing status.',
        action:FilledButton.icon(
          onPressed:_refresh,
          icon:const Icon(Icons.refresh_rounded),
          label:const Text('Retry status check'),
        ),
      ));
    }
    final analysis=payload?['analysis'] as Map<String,dynamic>?;
    final status=analysis?['status'] as String? ?? 'queued';
    final failed=['failed','expired','cancelled'].contains(status);
    final phaseIndex=current[status]??0;
    final onSurface=Theme.of(context).colorScheme.onSurface;
    return AtsPage(title:'CV analysis',actions:[
      IconButton(tooltip:'Refresh the processing status',
        onPressed:refreshing?null:_refresh,
        icon:refreshing
          ?const SizedBox(width:20,height:20,
            child:CircularProgressIndicator(strokeWidth:2))
          :const Icon(Icons.refresh_rounded)),
    ],child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const SizedBox(height:9),
      Row(children:[
        const AtsEyebrow('YOUR ANALYSIS JOURNEY'),
        const Spacer(),
        AtsStatusChip(value:status),
      ]),
      const SizedBox(height:16),
      Text(failed && analysis?['failure_code']=='not_a_cv'
        ?'Please upload a CV or résumé'
        :failed?'Something interrupted the analysis':
        'Making sense of your experience.',
        style:Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontWeight:FontWeight.w900,letterSpacing:-.7,height:1.12)),
      const SizedBox(height:11),
      Text(failed
        ?_diagnostic(analysis?['failure_code'] as String?)
        :'A careful read of your CV, followed by evidence-based job matching. '
          'Every stage reflects the latest server status.',
        style:TextStyle(fontSize:13,height:1.55,
          color:onSurface.withValues(alpha:.68))),
      const SizedBox(height:24),
      Container(width:double.infinity,padding:const EdgeInsets.all(21),
        decoration:BoxDecoration(color:AtsPalette.midnight,
          borderRadius:BorderRadius.circular(23)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Container(width:49,height:49,alignment:Alignment.center,
              decoration:BoxDecoration(
                color:Colors.white.withValues(alpha:.10),
                borderRadius:BorderRadius.circular(15)),
              child:Icon(failed?Icons.priority_high_rounded:
                phaseIndex>=3?Icons.psychology_outlined:Icons.auto_awesome_rounded,
                color:const Color(0xFF87E3DD),size:27)),
            const SizedBox(width:13),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('CURRENT STAGE',style:TextStyle(color:Color(0xFF87E3DD),
                fontWeight:FontWeight.w900,fontSize:10,letterSpacing:1.4)),
              const SizedBox(height:5),
              Text(failed?'Requires attention':phases[phaseIndex.clamp(0,4).toInt()].$2,
                style:const TextStyle(color:Colors.white,fontSize:17,
                  fontWeight:FontWeight.w800)),
            ])),
          ]),
          const SizedBox(height:18),
          if(!failed)const ClipRRect(
            borderRadius:BorderRadius.all(Radius.circular(10)),
            child:LinearProgressIndicator(
              backgroundColor:Color(0xFF334562),minHeight:5,
              color:Color(0xFF87E3DD))),
          if(failed)const Text('No report was fabricated or saved as completed.',
            style:TextStyle(color:Color(0xFFBED1E4),fontSize:12)),
          const SizedBox(height:11),
          Text(failed?'The current request has stopped.':
            'Stage ${phaseIndex+1} of ${phases.length} · No estimated completion time',
            style:const TextStyle(color:Color(0xFFB6CBE0),fontSize:11)),
        ])),
      const SizedBox(height:25),
      const AtsSectionTitle('Processing timeline',
        subtitle:'A transparent view of the steps behind your report'),
      const SizedBox(height:14),
      AtsPanel(child:Column(children:[
        for(var i=0;i<phases.length;i++)_PhaseRow(
          index:i,phase:phases[i],active:!failed&&i==phaseIndex,
          complete:!failed&&i<phaseIndex,
          last:i==phases.length-1,
        ),
      ])),
      if(error!=null)...[
        const SizedBox(height:15),
        AtsInfoStrip(icon:Icons.wifi_off_outlined,message:error!,
          warning:true),
      ],
      if(status=='queued')...[
        const SizedBox(height:18),
        SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:restarting?null:_start,
          icon:const Icon(Icons.play_arrow_rounded),
          label:Text(restarting?'Contacting the processor…':'Start processing'))),
      ],
      if(failed)...[
        const SizedBox(height:18),
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:()=>Navigator.maybePop(context),
          icon:const Icon(Icons.arrow_back_rounded),
          label:const Text('Return to your workspace'))),
      ],
      const SizedBox(height:18),
      _Notice(icon:Icons.shield_outlined,color:AtsPalette.brand,
        message:'Your document remains private. The app will keep the result '
          'in your history when processing completes.'),
      const SizedBox(height:13),
      Center(child:TextButton.icon(onPressed:refreshing?null:_refresh,
        icon:const Icon(Icons.refresh_rounded,size:17),
        label:const Text('Refresh now'))),
      const SizedBox(height:7),
      const Center(child:Text('AI insights are advisory. Never add experience you do not have.',
        textAlign:TextAlign.center,
        style:TextStyle(color:AtsPalette.muted,fontSize:11,height:1.5))),
    ]));
  }
}
class _PhaseRow extends StatelessWidget{
  const _PhaseRow({required this.index,required this.phase,
    required this.active,required this.complete,required this.last});
  final int index;final (String,String,String,IconData) phase;
  final bool active,complete,last;
  @override Widget build(BuildContext context){
    final tone=complete?AtsPalette.success:active?AtsPalette.brand:AtsPalette.muted;
    return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Column(children:[
        AnimatedContainer(duration:const Duration(milliseconds:250),
          width:40,height:40,
          decoration:BoxDecoration(
            color:tone.withValues(alpha:active ? .14 : .08),
            borderRadius:BorderRadius.circular(13),
            border:active?Border.all(color:tone.withValues(alpha:.5)):null),
          child:complete?const Icon(Icons.check_rounded,color:AtsPalette.success):
            Icon(phase.$4,size:21,color:tone)),
        if(!last)Container(width:2,height:34,
          color:complete?AtsPalette.success.withValues(alpha:.35):
            Theme.of(context).dividerColor),
      ]),
      const SizedBox(width:14),
      Expanded(child:Padding(padding:const EdgeInsets.only(top:2,bottom:25),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Expanded(child:Text(phase.$2,style:TextStyle(
              fontSize:14,fontWeight:FontWeight.w800,
              color:active?tone:null))),
            if(active)const SizedBox(width:7),
            if(active)const SizedBox(width:13,height:13,
              child:CircularProgressIndicator(strokeWidth:2.1)),
          ]),
          const SizedBox(height:5),
          Text(phase.$3,style:TextStyle(
            color:Theme.of(context).colorScheme.onSurface.withValues(alpha:.7),
            fontSize:12,height:1.45)),
          if(complete)...[
            const SizedBox(height:5),
            const Text('Complete',style:TextStyle(
              color:AtsPalette.success,fontWeight:FontWeight.w700,fontSize:11)),
          ],
        ]))),
    ]);
  }
}
class _Notice extends StatelessWidget{
  const _Notice({required this.icon,required this.message,required this.color});
  final IconData icon;final String message;final Color color;
  @override Widget build(BuildContext context)=>Container(
    width:double.infinity,padding:const EdgeInsets.all(14),
    decoration:BoxDecoration(
      color:color.withValues(alpha:.07),
      borderRadius:BorderRadius.circular(13)),
    child:Row(children:[
      Icon(icon,size:19,color:color),
      const SizedBox(width:11),
      Expanded(child:Text(message,style:const TextStyle(
        color:AtsPalette.muted,fontSize:12,height:1.5))),
    ]));
}
