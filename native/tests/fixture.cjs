const http=require('node:http'),fs=require('node:fs')
const movie={Id:'movie',Type:'Movie',MediaType:'Video',Name:'Test pattern',ProductionYear:2026,Genres:['Animation'],Overview:'A local playback test.',UserData:{PlaybackPositionTicks:10000000,PlayedPercentage:10}}
const library={Id:'library',Type:'CollectionFolder',IsFolder:true,Name:'Movies'}
const rows=Array.from({length:10},(_,i)=>({...movie,Id:'movie'+i,Name:'Test pattern '+(i+1)}))
const server=http.createServer((req,res)=>{
 const path=new URL(req.url,'http://localhost').pathname
 console.log(req.method,path)
 const send=obj=>{res.setHeader('Content-Type','application/json');res.end(JSON.stringify(obj))}
 if(path==='/afterglow')return send(JSON.parse(fs.readFileSync('afterglow.json')))
 if(!req.headers.authorization && !req.url.includes('api_key=test')){res.writeHead(401);return res.end()}
 if(path.endsWith('/PlaybackInfo')){
  const id=path.split('/')[2]
  return send({MediaSources:[{Id:id,LiveStreamId:'live'+id,TranscodingUrl:'/Videos/'+id+'/stream'}],PlaySessionId:'session'+id})
 }
 if(path==='/Items/movie/Download'){res.setHeader('Content-Type','video/mp4');return res.end(fs.readFileSync('.tools/test.mp4'))}
 if(path==='/Items/book/Download')return res.end('Chapter one. '.repeat(100))
 if(path.includes('/Images/')){res.setHeader('Content-Type','image/jpeg');return res.end(fs.readFileSync('.tools/test.jpg'))}
 if(path.includes('/stream')){
  const audio=path.startsWith('/Audio/')
  const b=fs.readFileSync(audio?'.tools/test.m4a':'.tools/test.mp4')
  let from=Number((req.headers.range||'').match(/bytes=(\d+)/)?.[1]||0)
  res.setHeader('Accept-Ranges','bytes');res.setHeader('Content-Type',audio?'audio/mp4':'video/mp4')
  if(req.headers.range){res.statusCode=206;res.setHeader('Content-Range', 'bytes '+from+'-'+(b.length-1)+'/'+b.length)}
  return res.end(b.subarray(from))
 }
 if(path==='/Users/AuthenticateByName')return send({AccessToken:'test',User:{Id:'local',Name:'Viewer'}})
 if(path==='/UserViews')return send({Items:[library,{...library,Name:'Shows'},{...library,Name:'Music'},{...library,Name:'Books'}]})
 if(path==='/Items/Latest')return send(rows)
 if(/^\/Items\/[0-9a-f]{32}$/.test(path))return send({...movie,Id:path.slice(7)})
 if(path.startsWith('/Items/'))return send(movie)
 if(path.startsWith('/Sessions/')){req.on('data',data=>console.log(data.toString()));return res.end()}
 if(path==='/UserFavoriteItems/movie'){movie.UserData.IsFavorite=req.method==='POST';return send(movie.UserData)}
 return send({Items:rows,TotalRecordCount:rows.length})
})
server.listen(18341,'127.0.0.1')
setTimeout(()=>server.close(),300000).unref()