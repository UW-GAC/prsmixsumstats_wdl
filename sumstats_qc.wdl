version 1.0

workflow sumstats_qc {
    input {
        Array[String] sumstats_id
        Array[String] analysis
        Array[String] cluster
        Array[String] cohort
        Array[File] sumstats_files
    }

    scatter(i in range(length(sumstats_id))) {
        call extract_sumstats_info {
            input:
                sumstats_id = sumstats_id[i],
                analysis = analysis[i],
                cluster = cluster[i],
                cohort = cohort[i],
                sumstats_file = sumstats_files[i]
        }
    }

    call combine_included_variables {
        input:
            included_variables_files = extract_sumstats_info.included_variables_file
    }

    output {
        File included_variables_file = combine_included_variables.combined_included_variables_file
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
        File included_variables_file = "included_variables.tsv"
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
        File combined_included_variables_file = "included_variables.tsv"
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