# Predicting Hospital Appointment Non-Attendance

A healthcare analytics project that predicts patient no-shows to support efficient clinical resource allocation and continuity of care under Singapore's Healthier SG initiative. Developed as part of a team coursework project where each member built and benchmarked an independent modelling pipeline, this repository contains my R implementation.

Tools: R (data.table, rpart, rpart.plot, caTools, glm2, pROC, ggplot2)

## Dataset
* Source: Public Medical Appointment No-Shows dataset ([Kaggle](https://www.kaggle.com/datasets/joniarroba/noshowappointments)), containing 110,527 appointments. This dataset includes key variables such as booking lead time, patient age, SMS reminder indicator, and patient profile attributes.
* As patient-level healthcare records in Singapore are confidential, this dataset was used as an empirical proxy, supported by literature showing comparable no-show drivers (such as booking lead time and socioeconomic barriers) in local outpatient settings.

## My Role & Contributions
* Developed my own feature selection, training, validation, and evaluation workflow in R, comparing Logistic Regression and CART decision trees.
* Wrote the data description and exploratory data analysis (EDA) sections of the group report.
* Presented the CART model findings.

## Methodology

(to be continued)
