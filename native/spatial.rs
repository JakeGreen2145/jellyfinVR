// SPDX-License-Identifier: LGPL-2.1-or-later
// The VLC callback writes whole frames, including the format of each frame.
// Move the head transform to the *consumer* so queued sound follows the head.
use godot::classes::native::AudioFrame;
use std::sync::{Arc, atomic::{AtomicBool,AtomicU32,AtomicU8,Ordering::Relaxed}};

#[derive(Default)]
pub(crate) struct Stage {
    pub registered: AtomicBool,
    pub enabled: AtomicBool,
    pub channels: AtomicU8,
    pub directions: [AtomicU32; 16],
    pub peaks: [AtomicU32; 8],
}

#[derive(Clone,Copy)]
pub(crate) struct Frame {
    pub pcm: [f32;8],
    pub count: usize,
}

pub(crate) struct Renderer {
    pub stage: Arc<Stage>,
    history: [[f32;128];8],
    filter: [[f32;2];8],
    position: usize,
    smooth: [f32;16],
    target: [f32;16],
    pub peaks: [f32;8],
    rate: f32,
    last: usize,
}

impl Renderer {
    pub fn new(stage: Arc<Stage>, rate: f32) -> Self {
        Self { stage, history:[[0.;128];8],filter:[[0.;2];8],position:0,
               smooth:[0.;16],target:[0.;16], peaks:[0.;8], rate,last:0 }
    }

    pub fn clear(&mut self) {
        self.history=[[0.;128];8];
        self.filter=[[0.;2];8];
        self.last=0;
    }

    pub fn begin(&mut self) {
        self.peaks.fill(0.);
        for (to,from) in self.target.iter_mut().zip(&self.stage.directions) {
            *to=f32::from_bits(from.load(Relaxed));
        }
    }

    pub fn end(&self) {
        for (peak,slot) in self.peaks.iter().zip(&self.stage.peaks) {
            slot.fetch_max(peak.to_bits(),Relaxed);
        }
    }

    pub fn render(&mut self, frame: Frame) -> AudioFrame {
        let n=frame.count;
        if n!=self.last {
            self.clear();
            self.smooth=self.target;
            self.last=n;
        }
        if n==2 { return AudioFrame {left:frame.pcm[0],right:frame.pcm[1]}; }
        let spatial=self.stage.enabled.load(Relaxed);
        let mut ears=[0.;2];
        // VLC WG4 order is L R [ML MR] RL RR C LFE. Map to the same
        // virtual stage L R SL SR RL RR C LFE for both layouts.
        for (k,&input) in frame.pcm[..n].iter().enumerate() {
            let i=if n==6 && k>=4 {k+2} else {k};
            self.peaks[i]=self.peaks[i].max(input.abs());
            self.history[i][self.position]=input;
            if i==7 {
                for ear in &mut ears { *ear+=input*0.38; }
                continue;
            }
            if !spatial {
                if i==6 { ears[0]+=0.707*input; ears[1]+=0.707*input; }
                else { ears[i%2]+=input*if i<2 {1.} else {0.707}; }
                continue;
            }
            for j in [i*2,i*2+1] {
                self.smooth[j]+=0.006*(self.target[j]-self.smooth[j]);
            }
            let x=self.smooth[2*i];
            let back=self.smooth[2*i+1].max(0.);
            for (e,out) in ears.iter_mut().enumerate() {
                // Fractional interaural delay, equal-power pan and a one-pole
                // head shadow filter. The LFE above stays non-directional.
                let pan=if e==0 {-x} else {x};
                let far=(-pan).max(0.);
                let delay=(far*0.00064*self.rate).min(126.);
                let at=(self.position+128-delay as usize)&127;
                let a=self.history[i][at];
                let sample=a+(self.history[i][(at+127)&127]-a)*delay.fract();
                let low=&mut self.filter[i][e];
                *low+=(sample-*low)*(0.94-0.59*far-0.21*back);
                *out+=*low*(0.5+0.42*pan).sqrt()*(1.-0.13*back);
            }
        }
        self.position=(self.position+1)&127;
        AudioFrame {left:(ears[0]*0.63).tanh(),right:(ears[1]*0.63).tanh()}
    }
}
