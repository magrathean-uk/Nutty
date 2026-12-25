import SwiftUI

/// The strip of bark that was run over last, unrolled and seen from outside, with the way one took and the
/// branch that ended it. The squirrel stands in the middle, so a turn round the back stays in one piece.
struct BarkStrip: View {
    let mishap: Mishap
    let ivory, accent: Color

    var body: some View {
        Canvas {context,size in
            let across = size.width/CGFloat(2 * .pi*Course.radius), tall = size.height/CGFloat(Mishap.below+Mishap.above)
            let middle = mishap.place
            func x(_ angle: Float) -> CGFloat {size.width/2+CGFloat(Climb.wrap(angle-middle.angle)*Course.radius)*across}
            func y(_ height: Float) -> CGFloat {CGFloat(middle.height+Mishap.above-height)*tall}

            // Furrows, always the same ones, so that it reads as bark.
            for i in 0..<15 {
                let at = (CGFloat(i)+0.5+0.3*sin(CGFloat(i)*2.4))/15*size.width
                var line = Path()
                line.move(to:CGPoint(x:at,y:-4))
                for step in 1...6 {
                    line.addLine(to:CGPoint(x:at+3*sin(CGFloat(step*3+i*5)),y:CGFloat(step)/6*(size.height+8)-4))
                }
                context.stroke(line,with:.color(.black.opacity(0.28)),lineWidth:i%3 == 0 ? 2 : 1)
            }
            for limb in mishap.limbs {
                let wide = CGFloat(limb.halfWidth*Course.radius)*across, deep = CGFloat(limb.radius)*tall, high = max(deep,wide*0.75)
                // Seen end on it is nearly round. Its lower edge, which is what one runs into, stays true.
                // One that reaches over the seam shows on both edges.
                for shift in [-size.width,0,size.width] {
                    let box = CGRect(x:x(limb.angle)+shift-wide,y:y(limb.height)+deep-2*high,width:2*wide,height:2*high)
                    guard box.maxX > 0 && box.minX < size.width else {continue}
                    let round = Path(ellipseIn:box)
                    context.fill(round,with:.color(Color(red:0.16,green:0.10,blue:0.065)))
                    context.stroke(round,with:.color(.white.opacity(0.35)),lineWidth:1)
                    context.stroke(Path(ellipseIn:box.insetBy(dx:wide*0.45,dy:high*0.45)),with:.color(.white.opacity(0.16)),lineWidth:1)
                    guard limb == mishap.struck else {continue}
                    // The side that was hit is drawn thick, and all of it when it was met dead on.
                    var part = context
                    if abs(mishap.side) >= 0.4 {
                        let left = mishap.side > 0
                        part.clip(to:Path(CGRect(x:left ? box.minX-4 : box.midX+wide*0.2,y:box.minY-4,width:wide*0.8+4,height:2*high+8)))
                    }
                    part.stroke(round,with:.color(accent),lineWidth:3)
                }
            }
            var way = Path()
            for (i,place) in mishap.way.enumerated() {
                let p = CGPoint(x:x(place.angle),y:y(place.height))
                // Round the back it goes on from the other edge.
                if i == 0 || abs(p.x-(way.currentPoint?.x ?? p.x)) > size.width/2 {way.move(to:p)} else {way.addLine(to:p)}
            }
            context.stroke(way,with:.color(ivory),style:StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round))
            // The body at its true size.
            let half = CGSize(width:CGFloat(Climb.Tuning.bodyHalfWidth*Course.radius)*across,height:CGFloat(Climb.Tuning.bodyHalfLength)*tall)
            let body = CGRect(x:size.width/2-half.width,y:y(middle.height)-half.height,width:2*half.width,height:2*half.height)
            context.fill(Path(roundedRect:body,cornerRadius:half.width*0.9),with:.color(ivory))
        }
        .background(LinearGradient(colors:[Color(red:0.34,green:0.27,blue:0.20),Color(red:0.25,green:0.19,blue:0.14)],
                                   startPoint:.top,endPoint:.bottom))
        .clipShape(RoundedRectangle(cornerRadius:10,style:.continuous))
        .overlay {RoundedRectangle(cornerRadius:10,style:.continuous).strokeBorder(.white.opacity(0.18))}
        .accessibilityHidden(true)
    }
}

/// Everything the result screen says between its title and its buttons. `full` is without the picture
/// when there is no room for it.
struct ResultView: View {
    let result: RunResult
    let full: Bool
    let ivory, accent: Color
    @ScaledMetric private var textScale: CGFloat = 1
    private func readable(_ points: CGFloat) -> CGFloat {size(points,textScale)}
    private func font(_ points: CGFloat, _ weight: Font.Weight) -> Font {.system(size:readable(points),weight:weight,design:.rounded)}

    @ViewBuilder private var counts: some View {
        Text("Trees reached  \(result.trees)")
        Text("Acorns  \(result.acorns)")
    }
    private var bestLine: String {
        let pace = result.tempo == .standard ? "" : "  ·  \(result.tempo.name) pace"
        return (result.record ? "New best" : String(format:"Best  %.1f m",result.best))+pace
    }
    private func cause(_ mishap: Mishap) -> some View {
        VStack(alignment:full ? .leading : .center,spacing:readable(3)) {
            Text(mishap.words).font(font(16,.bold))
            if let advice = mishap.advice {
                Text(advice).font(font(14,.medium)).foregroundStyle(ivory.opacity(0.85))
            }
            if let cleared = result.practice {
                Label(cleared ? "Cleared it in practice" : "Hit it again in practice",systemImage:cleared ? "checkmark" : "arrow.counterclockwise")
                    .font(font(14,.semibold)).foregroundStyle(cleared ? accent : ivory)
            }
        }
        .multilineTextAlignment(full ? .leading : .center)
        .fixedSize(horizontal:false,vertical:true)
    }
    private func goal(_ news: Goal.News) -> some View {
        VStack(spacing:readable(2)) {
            HStack(alignment:.firstTextBaseline,spacing:readable(6)) {
                Image(systemName:news.done ? "checkmark.circle.fill" : "scope").foregroundStyle(accent)
                Text("\(news.words)\(Text(news.of > 1 && !news.done ? "  \(news.have) of \(news.of)" : "").foregroundStyle(ivory.opacity(0.75)))")
            }
            .font(font(14,.semibold))
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(news.done ? "Goal reached. \(news.words)" : "Goal. \(news.words)"+(news.of > 1 ? ". \(news.have) of \(news.of)" : ""))
            if let next = news.next {
                Text("Next: \(next)").font(font(14,.medium)).foregroundStyle(ivory.opacity(0.85))
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal:false,vertical:true)
    }

    var body: some View {
        VStack(spacing:readable(9)) {
            VStack(spacing:readable(3)) {
                Text("\(result.metres, specifier:"%.1f") m").font(font(40,.bold)).monospacedDigit()
                Text(bestLine).font(font(17,.semibold)).foregroundStyle(result.record ? accent : ivory)
                // Large text or a long run puts the two counts on their own lines.
                ViewThatFits(in:.horizontal) {
                    HStack(spacing:readable(22)) {counts}
                    VStack(spacing:readable(2)) {counts}
                }
                .font(font(16,.medium)).monospacedDigit().lineLimit(1)
            }
            if let mishap = result.mishap {
                if full {
                    HStack(spacing:readable(14)) {
                        BarkStrip(mishap:mishap,ivory:ivory,accent:accent).frame(width:readable(132),height:readable(116))
                        cause(mishap)
                    }
                    .accessibilityElement(children:.combine)
                } else {
                    cause(mishap).accessibilityElement(children:.combine)
                }
            }
            if let news = result.goal {goal(news)}
            if let coat = result.coat {
                Label("New coat in Options: \(coat.name)",systemImage:"sparkles")
                    .font(font(14,.semibold)).foregroundStyle(accent)
            }
        }
        .foregroundStyle(ivory)
    }
}
