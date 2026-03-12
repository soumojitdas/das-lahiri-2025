data {
  int<lower=0> N;  // Number of observations
  int<lower=0> J;  // Number of bc groups
  int<lower=0> S;  // Number of states
  int<lower=0> JS;  // Number of state-bc combinations
  int<lower=1,upper=J> bc[N];  // Group identifiers (bc groups)
  int<lower=1,upper=S> State[N];  // State identifiers
  int<lower=1,upper=2> gender[N];  // Gender identifiers
  int<lower=1,upper=JS> State_bc[N];  // State-bc combinations
  int<lower=0,upper=1> y[N];  // Binary outcome
  vector[N] age;  // Age covariate
  vector[N] est_C1;  // Estimation covariate
  vector[N] wts;  // Weights (used in true model only)
  vector[N] rep;  // Representation covariate
}

parameters {
  // Variance components for state-level and state-bc level random effects
  real<lower=0> sigma_v_true;
  real<lower=0> sigma_v_biased;
  real<lower=0> sigma_u_true;
  real<lower=0> sigma_u_biased;
  
  // Non-centered parameterization for random effects
  vector[S] z_v_true;
  vector[S] z_v_biased;
  vector[JS] z_u_true;
  vector[JS] z_u_biased;

  // Fixed effects for group intercepts
  real a_true[J];  // Group-specific intercepts for the true model
  real a_biased[J];  // Group-specific intercepts for the biased model

  // Population-level coefficients
  vector[3] b_true;  // Coefficients for the true model
  vector[2] b_biased;  // Simplified coefficients for the biased model

  // Gender-specific slopes
  vector[2] c_true;  // Gender-specific slopes for the true model
  vector[2] c_biased;  // Gender-specific slopes for the biased model
}

transformed parameters {
  vector[S] v_true = sigma_v_true * z_v_true;  // State-level random effects for true model
  vector[S] v_biased = sigma_v_biased * z_v_biased;  // State-level random effects for biased model
  vector[JS] u_true = sigma_u_true * z_u_true;  // State-bc random effects for true model
  vector[JS] u_biased = sigma_u_biased * z_u_biased;  // State-bc random effects for biased model

  vector[N] eta_true;  // Linear predictor for the true model
  vector[N] eta_biased;  // Linear predictor for the biased model
  vector[N] theta_true;  // Probabilities for the true model
  vector[N] theta_biased;  // Probabilities for the biased model
  
  // True model (with weights)
  for (i in 1:N) {
    eta_true[i] = a_true[bc[i]] + v_true[State[i]] + u_true[State_bc[i]] +
                  age[i] * c_true[gender[i]] + est_C1[i] * b_true[1] +
                  wts[i] * b_true[2] + rep[i] * b_true[3];
    theta_true[i] = inv_logit(eta_true[i]);
  }
  
  // Biased model (without weights)
  for (i in 1:N) {
    eta_biased[i] = a_biased[bc[i]] + v_biased[State[i]] + u_biased[State_bc[i]] +
                    age[i] * c_biased[gender[i]] + est_C1[i] * b_biased[1] +
                    rep[i] * b_biased[2];
    theta_biased[i] = inv_logit(eta_biased[i]);
  }
}

model {
  // Non-centered parameterization priors for random effects
  z_v_true ~ normal(0, 1);
  z_v_biased ~ normal(0, 1);
  z_u_true ~ normal(0, 1);
  z_u_biased ~ normal(0, 1);

  // Priors for variance components
  sigma_v_true ~ cauchy(0, 2.5);  // Half-Cauchy prior
  sigma_v_biased ~ cauchy(0, 2.5);
  sigma_u_true ~ cauchy(0, 2.5);
  sigma_u_biased ~ cauchy(0, 2.5);

  // Priors for intercepts and coefficients
  a_true ~ normal(0, 5);
  a_biased ~ normal(0, 5);
  b_true ~ normal(0, 5);  
  b_biased ~ normal(0, 5);
  c_true ~ normal(0, 5);
  c_biased ~ normal(0, 5);

  // Likelihood for the true model (with weights)
  y ~ bernoulli_logit(eta_true);

  // Likelihood for the biased model (without weights)
  y ~ bernoulli_logit(eta_biased);
}

generated quantities {
  vector[N] bias;  // Bias term (difference between true and biased probabilities)
  vector[N] log_lik_true;  // Log-likelihood for the true model
  vector[N] log_lik_biased;  // Log-likelihood for the biased model

  // Log-likelihood for the true model
  for (i in 1:N) {
    log_lik_true[i] = bernoulli_logit_lpmf(y[i] | eta_true[i]);
  }

  // Log-likelihood for the biased model
  for (i in 1:N) {
    log_lik_biased[i] = bernoulli_logit_lpmf(y[i] | eta_biased[i]);
  }

  // Bias between true and biased model
  bias = theta_true - theta_biased;
}
