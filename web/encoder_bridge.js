/* Local-only FFmpeg WebAssembly bridge. Source frames never leave the device. */
let encoder=null, settings=null, frameBytes=0, canvas=null, context=null;
window.doodleEncoderBegin=async function(json){
  settings=JSON.parse(json);frameBytes=0;
  encoder=new FFmpegWASM.FFmpeg();
  const base=new URL('vendor/ffmpeg/',document.baseURI);
  await encoder.load({coreURL:new URL('ffmpeg-core.js',base).href,wasmURL:new URL('ffmpeg-core.wasm',base).href});
  canvas=new OffscreenCanvas(settings.width,settings.height);
  context=canvas.getContext('2d',{willReadFrequently:true});
  for(let i=0;i<settings.audio.length;i++){
    const data=Uint8Array.from(atob(settings.audio[i].data),c=>c.charCodeAt(0));
    await encoder.writeFile('audio'+i+'.'+settings.audio[i].extension,data);
  }
};
window.doodleEncoderFrame=async function(bytes,index){
  if(!encoder)throw new Error('Export cancelled');
  context.putImageData(new ImageData(new Uint8ClampedArray(bytes),settings.width,settings.height),0,0);
  const blob=await canvas.convertToBlob({type:'image/png'});
  const data=new Uint8Array(await blob.arrayBuffer());frameBytes+=data.length;
  if(frameBytes>256*1024*1024)throw new Error('This scene exceeds the browser export memory budget. Export individual scenes.');
  await encoder.writeFile('frame_'+String(index).padStart(6,'0')+'.png',data);
};
window.doodleEncoderFinish=async function(){
  if(!encoder)throw new Error('Export cancelled');
  const args=['-framerate',String(settings.fps || '30'),'-i','frame_%06d.png'];
  for(let i=0;i<settings.audio.length;i++){
    args.push('-i','audio'+i+'.'+settings.audio[i].extension);
  }
  if(settings.audio.length){
    args.push('-filter_complex',settings.audioFilter,'-map','0:v','-map','[aout]','-c:a','aac','-ar',String(Math.min(settings.sampleRate || 48000,48000)),'-ac',String(settings.channels || 2));
  }
  if (settings.audio?.length && settings.audioKbps) args.push('-b:a',String(settings.audioKbps)+'k');
  args.push('-c:v','libx264','-preset','veryfast','-pix_fmt','yuv420p',...(settings.encodingArguments || []),'-t',String(settings.duration),'-movflags','+faststart','output.mp4');
  const result=await encoder.exec(args);
  if(result!==0)throw new Error('FFmpeg returned '+result);
  return await encoder.readFile('output.mp4');
};
window.doodleEncoderAbort=async function(){if(encoder)encoder.terminate();encoder=null;settings=null;canvas=null;context=null;};

// Browser decoding is local and independent of the export worker.
window.mbsketchDecodeWaveform = async function(encoded) {
  const audio = new AudioContext();
  try {
    const bytes = Uint8Array.from(atob(encoded), c => c.charCodeAt(0));
    const buffer = await audio.decodeAudioData(bytes.buffer);
    const step = Math.max(1, Math.round(buffer.sampleRate / 50)), peaks=[];
    for(let start=0;start<buffer.length;start+=step){
      let peak=0;
      for(let c=0;c<buffer.numberOfChannels;c++){
        const data=buffer.getChannelData(c);
        for(let i=start;i<Math.min(start+step,buffer.length);i++) peak=Math.max(peak,Math.abs(data[i]));
      }
      peaks.push(Math.min(1,peak));
    }
    return JSON.stringify({peaks,duration:buffer.duration});
  } finally { await audio.close(); }
};
