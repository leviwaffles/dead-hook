// Crop and enlarge part of a screenshot: node tools/crop.mjs in out x y w h scale
import sharp from 'sharp'; const [,,i,o,x,y,w,h,s]=process.argv; await sharp(i).extract({left:+x,top:+y,width:+w,height:+h}).resize(Math.round(w*s),null,{kernel:'nearest'}).toFile(o)
