version 1.0

workflow sumstats_qc {
    input {
        Array[String] sumstats_id
        Array[String] analysis
        Array[String] cluster
        Array[string] cohort
        Array[File] sumstats_files
    }

    scatter(zip(sumstats_id, analysis, cluster, cohort, sumstats_files) as (sumstats_id, sumstats_file)) {
        call extract_sumstat_info {
            input:
                sumstats_id = sumstats_id,
                analysis = analysis,
                cluster = cluster,
                cohort = cohort,
                sumstats_file = sumstats_file
        }
    }

    call combine_included_variables {
        input:
            included_variables_files = extract_sumstat_info.included_variables
    }

    output {
        File combined_included_variables = combine_included_variables.included_variables_file
        #File combined_sumstats = combine.sumstats
        #File combine_log = combine.log
        #Int nobs = combine.nobs
    }
}


task extract_sumstats_info {
    input {
        String sumstats_id
        String analysis
        String cluster
        String cohort
        File sumstats_file
    }

    command <<<
    R << RSCRIPT
        library(tidyverse)
        sumstats = readRDS("~{sumstats_file}")
        included_variables = tibble(
            id="~{sumstats_id}",
            analysis="~{analysis}",
            cluster="~{cluster}",
            cohort="~{cohort}",
            variables=colnames(sumstats[["xx"]])
        )
        write_tsv(included_variables, "included_variables.tsv")

        
    RSCRIPT
    >>>

    output {
        File included_variables = "included_variables.tsv"
    }

    runtime {
        docker: "rocker/tidyverse:4.2.2"
        memory: "16 GB"
        disks: "local-disk 100 SSD"
    }
}


task combine_included_variables {
    input {
        Array[File] included_variables_files
    }

    command <<<
    R << RSCRIPT
        library(tidyverse)
        files = str_split("~{sep=' ' included_variables_files}", " ")[[1]]
        included_variables = lapply(files, read_tsv, show_col_types = FALSE) %>% bind_rows()
        write_tsv(included_variables, "included_variables.tsv")
    RSCRIPT
    >>>

    output {
        File included_variables_file = "included_variables.tsv"
    }

    runtime {
        docker: "rocker/tidyverse:4.2.2"
        memory: "16 GB"
        disks: "local-disk 100 SSD"
    }
}

# task run_qc {
#     input {
#         File combined_included_variables
#     }

#     command <<<
#     R << RSCRIPT
#         library(tidvyerse)

#         included_variables = read_tsv("~{combined_included_variables}")
#         # Group by 
#     RSCRIPT
#     >>>

#     output {
#     }

#     runtime {
#         docker: "rocker/tidyverse:4.2.2"
#         memory: "16 GB"
#         disks: "local-disk 100 SSD"
#     }
# }