import {strict as assert} from 'node:assert';
import {parseWeather,handler} from './handler.ts';
const now=Date.parse('2026-11-10T12:00:00Z');
Deno.test('clima real reconhece Rain/Thunderstorm, mantendo condições distintas',()=>{
 assert.deepEqual(parseWeather({dt:now/1000,weather:[{main:'Rain'},{main:'Thunderstorm'},{main:'Rain'}]},now).conditions,['Rain','Thunderstorm']);
 assert.deepEqual(parseWeather({dt:now/1000,weather:[{main:'Drizzle'}]},now).conditions,['Drizzle']);
});
Deno.test('dados ausentes, inventados, antigos ou futuros não confirmam medalha',()=>{
 for(const data of [{},{dt:now/1000,weather:[{main:'custom Rain'}]},{dt:now/1000-6000,weather:[{main:'Rain'}]},{dt:now/1000+600,weather:[{main:'Rain'}]}]) {
  assert.throws(()=>parseWeather(data,now));
 }
});
Deno.test('consulta anônima não acessa provedor nem configurações privadas',async()=>{
 const result=await handler(new Request('https://example.invalid/strider-weather',{method:'POST',body:'{}'}));
 assert.equal(result.status,401);
});
