export const ARENA_RESULT_FIXTURES = {
  loading: { variant:'loading' },
  unconfirmed: { variant:'unconfirmed', view:{ outcome:'unconfirmed', myName:'Player One', oppName:'Player Two', myScore:7, oppScore:6, answered:13, correct:7, wrong:6, accuracy:54, stake:2, scDelta:0, review:[], serverCourse:null } },
  win: { variant:'win', view:{ outcome:'win', myName:'Player One', oppName:'Player Two', myScore:9, oppScore:6, answered:15, correct:9, wrong:6, accuracy:60, stake:2, scDelta:2, review:[], serverCourse:'Anatomy' } },
  loss: { variant:'loss', view:{ outcome:'loss', myName:'Player One', oppName:'Player Two', myScore:5, oppScore:8, answered:13, correct:5, wrong:8, accuracy:38, stake:2, scDelta:-2, review:[{question:'Sample missed question?', selected:'A', correctAnswer:'B'}], serverCourse:'FON' } },
  draw: { variant:'draw', view:{ outcome:'draw', myName:'Player One', oppName:'Player Two', myScore:7, oppScore:7, answered:14, correct:7, wrong:7, accuracy:50, stake:2, scDelta:0, review:[], serverCourse:'Medsurg' } },
  forfeit: { variant:'forfeit', view:{ outcome:'loss', reason:'You left the match', myName:'Player One', oppName:'Player Two', myScore:0, oppScore:0, answered:0, correct:0, wrong:0, accuracy:0, stake:2, scDelta:-2, review:[], serverCourse:null } },
  practice: { variant:'practice', view:{ outcome:'practice', myName:'Player One', oppName:'Player Two', myScore:8, oppScore:5, answered:13, correct:8, wrong:5, accuracy:62, stake:0, scDelta:0, review:[], serverCourse:'Anatomy' } },
};
export default ARENA_RESULT_FIXTURES;
