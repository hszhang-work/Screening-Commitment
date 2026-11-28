// Standalone static Hamiltonian Monte Carlo for a Bernoulli-logit model.
// The R driver writes one numeric input per model and reads draw-level output.
#include <algorithm>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <vector>

using Vec = std::vector<double>;
using IntVec = std::vector<int>;
constexpr double infinity = std::numeric_limits<double>::infinity();

double inv_logit(double x) {
    return x >= 0 ? 1.0 / (1.0 + std::exp(-x)) : std::exp(x) / (1.0 + std::exp(x));
}

struct Model {
    int n, p, groups, focus;
    double slope_sd, group_sd;
    Vec design, exposure;
    IntVec y, patron;

    double predict(const Vec& q, int i, double sigma) const {
        double eta = sigma * q[p + 1 + patron[i]];
        for (int j = 0; j < p; ++j) eta += design[i*p+j] * q[j];
        return eta;
    }

    double evaluate(const Vec& q, Vec& grad) const {
        std::fill(grad.begin(), grad.end(), 0.0);
        const double sigma = std::exp(q[p]);
        if (!std::isfinite(sigma) || sigma > 1e8) return -infinity;
        double lp = q[p] - 0.5 * std::pow(sigma / group_sd, 2);
        grad[p] = 1.0 - std::pow(sigma / group_sd, 2); // Half-normal prior and Jacobian
        for (int j = 0; j < p; ++j) {
            const double sd = j == 0 ? 2.0 : slope_sd;
            lp -= 0.5 * std::pow(q[j] / sd, 2);
            grad[j] -= q[j] / (sd * sd);
        }
        for (int j = p+1; j < int(q.size()); ++j) {
            lp -= 0.5 * q[j] * q[j];
            grad[j] = -q[j];
        }
        for (int i = 0; i < n; ++i) {
            const double eta = predict(q, i, sigma);
            double signed_eta = (y[i] == 1 ? -eta : eta);
            lp -= std::max(0.0, signed_eta) + std::log1p(std::exp(-std::abs(signed_eta)));
            double residual = y[i] - inv_logit(eta);
            for (int j = 0; j < p; ++j) grad[j] += residual * design[i*p+j];
            const int k = p + 1 + patron[i];
            grad[k] += residual * sigma;
            grad[p] += residual * sigma * q[k];
        }
        return lp;
    }
};

double kinetic(const Vec& momentum) {
    double value = 0;
    for (double v: momentum) value += v*v;
    return value * 0.5;
}

int main(int argc, char* argv[]) {
    if (argc != 4) throw std::runtime_error("Expected input, draws and diagnostics filenames");
    std::ifstream in(argv[1]);
    std::ofstream draws(argv[2]), diagnostics(argv[3]);
    if (!in || !draws || !diagnostics) throw std::runtime_error("Cannot open input or output");
    Model m;
    int seed, warmup, retained;
    in >> m.n >> m.p >> m.groups >> m.focus >> m.slope_sd >> m.group_sd >> seed >> warmup >> retained;
    m.design.resize(m.n*m.p); m.y.resize(m.n); m.patron.resize(m.n); m.exposure.resize(m.n);
    for(int i=0; i<m.n; ++i) {
        in >> m.y[i] >> m.patron[i] >> m.exposure[i];
        for(int j=0; j<m.p; ++j) in >> m.design[i*m.p+j];
    }
    if (!in) throw std::runtime_error("Incomplete model input");
    draws << std::setprecision(10);
    const int dim = m.p + 1 + m.groups;
    std::normal_distribution<double> normal(0.0, 1.0);
    std::uniform_real_distribution<double> uniform(0.0, 1.0);

    for(int chain=0; chain<4; ++chain) {
        std::mt19937_64 rng(seed + chain * 12347);
        Vec q(dim), grad(dim);
        for (double& v:q) v = 0.65 * normal(rng);
        q[m.p] = -1.0 + 0.55 * chain;
        double lp = m.evaluate(q,grad);
        for(int k=0;k<dim;++k) { // Test every derivative away from zero before sampling.
            Vec shifted=q, other(dim);
            const double delta=1e-5;
            shifted[k]+=delta; double hi=m.evaluate(shifted,other);
            shifted[k]-=2*delta; double lo=m.evaluate(shifted,other);
            if(std::abs((hi-lo)/(2*delta)-grad[k]) > 1e-4*(1+std::abs(grad[k])))
                throw std::runtime_error("Gradient check failed");
        }
        double step=0.075, batch_accept=0, retained_accept=0;
        int divergences=0;
        for (int it=0; it<warmup+retained; ++it) {
            const double eps = step * (0.8 + 0.4*uniform(rng));
            const int steps = std::max(1, int((0.75+2.30*uniform(rng))/eps));
            Vec candidate=q, force=grad, momentum(dim);
            for(double& v:momentum) v=normal(rng);
            const double start_H=-lp+kinetic(momentum);
            double candidate_lp=lp;
            for(int j=0;j<dim;++j) momentum[j]+=0.5*eps*force[j];
            for(int leap=0;leap<steps;++leap) {
                for(int j=0;j<dim;++j) candidate[j]+=eps*momentum[j];
                candidate_lp=m.evaluate(candidate,force);
                if(!std::isfinite(candidate_lp)) break;
                const double interval=(leap+1==steps ? 0.5 : 1.0)*eps;
                for(int j=0;j<dim;++j) momentum[j]+=interval*force[j];
            }
            const double error=-candidate_lp+kinetic(momentum)-start_H;
            const double accept=std::isfinite(error) ? std::exp(std::min(0.0,-error)) : 0.0;
            if(uniform(rng)<accept) {q.swap(candidate); grad.swap(force); lp=candidate_lp;}
            if(it<warmup) {
                batch_accept+=accept;
                if((it+1)%25==0) {
                    step=std::clamp(step*std::exp(0.7*(batch_accept/25.0-0.975)),0.015,0.09);
                    batch_accept=0;
                }
                continue;
            }
            retained_accept+=accept;
            if(!std::isfinite(error) || std::abs(error)>100) ++divergences;
            draws << chain+1;
            for(int j=0;j<m.p;++j) draws << ' ' << q[j];
            const double sigma=std::exp(q[m.p]);
            draws << ' ' << sigma;
            for(int k=0;k<m.groups;++k) draws << ' ' << sigma*q[m.p+1+k];
            int event_count=0, exposed_count=0;
            IntVec group_events(m.groups);
            double risk0=0, risk1=0;
            for(int i=0;i<m.n;++i) {
                const double eta=m.predict(q,i,sigma);
                const int rep=int(uniform(rng)<inv_logit(eta));
                event_count+=rep; exposed_count+=rep*int(m.exposure[i]); group_events[m.patron[i]]+=rep;
                const double base=eta-q[m.focus]*m.exposure[i];
                risk0+=inv_logit(base); risk1+=inv_logit(base+q[m.focus]);
            }
            draws << ' ' << risk0/m.n << ' ' << risk1/m.n << ' ' << (risk1-risk0)/m.n
                  << ' ' << event_count << ' ' << exposed_count << ' '
                  << std::count(group_events.begin(),group_events.end(),0) << '\n';
        }
        diagnostics << chain+1 << ' ' << step << ' ' << retained_accept/retained << ' ' << divergences << '\n';
    }
}
