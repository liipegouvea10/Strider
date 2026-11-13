import 'package:flutter_test/flutter_test.dart';
import 'package:strider/anticheat_corrida.dart';
void main(){
 test('average boundary',(){expect(AntiCheatCorrida.validarMedia(22,3600),isNull);expect(AntiCheatCorrida.validarMedia(23,3600),isNotNull);});
 test('isolated jump ignored',(){final a=AntiCheatCorrida();expect(a.segmento(1000,2),false);expect(a.motivo,isNull);a.segmento(10,5);expect(a.motivo,isNull);});
 test('sustained vehicle evidence blocks',(){final a=AntiCheatCorrida();for(var i=0;i<6;i++){a.segmento(30,5,veiculo:true);}expect(a.motivo,isNotNull);});
 test('ordinary running does not block',(){final a=AntiCheatCorrida();for(var i=0;i<100;i++){a.segmento(15,5);}expect(a.motivo,isNull);});
}
