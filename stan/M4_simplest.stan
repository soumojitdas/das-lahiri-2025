data {
  int<lower=0> N;
  int<lower=0> J; // bcd = 16 or 8
  int<lower=0> S; // no. of states = 51
  int<lower=0> JS;
  int<lower=1,upper=J> bc[N];
  int<lower=1,upper=S> State[N];
  int<lower=1,upper=2> gender[N];
  int<lower=1,upper=JS> State_bc[N];
  int<lower=0,upper=1> y[N];
  vector[N] age;
  vector[N] est_C1; # Comorbidity FB
  vector[N] est_C2; # Flu shot rate Fb
  vector[N] Z1; # Test rate CovidTrack
  vector[N] Z2; # Positivity rate CovidTrack
  vector[N] wts;
  vector[N] rep;
}

parameters {
  real a[J]; // group specific intercepts
  vector[2] b; // pop level coeffs/slopes
  vector[2] c; // gender specific slopes
  real v[S]; // state specific random errors
  real u[JS];
  real<lower=0> sigma_v;
  real<lower=0> sigma_u;
}

transformed parameters {
  real eta[N]; // linear predictor
  real theta[N]; // probs
  // matrix[S, 112] Theta;
  
  
  for (i in 1:N) {
    
    eta[i] = a[bc[i]] + v[State[i]] + u[State_bc[i]] + age[i] * c[gender[i]] + 
    est_C1[i] * b[1] + rep[i] * b[2];
    
    theta[i] = inv_logit(eta[i]); // success probs
  }
  
  
}

model {
  // a ~ normal(0, 10);
  // b ~ normal(0, 5);
  // // b_Z3 ~ normal(0, 5);
  // c ~ normal(0, 5);
  v ~ normal(0, sigma_v);
  // u ~ normal(0, sigma_u);
  // s ~ normal(0, sigma_s);
  
  for (i in 1:N) {
    y[i] ~ bernoulli_logit(eta[i]);
  }
  
}

generated quantities {
  vector[N] log_lik;
  for (n in 1:N) {
    log_lik[n] = bernoulli_logit_lpmf(y[n] | eta[n]);
  }
}
